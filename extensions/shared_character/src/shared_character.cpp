#include <dmsdk/sdk.h>
#include <dmsdk/gameobject/component.h>
#include <dmsdk/gamesys/script.h>
#include <dmsdk/rig/rig.h>
#include <dmsdk/gamesys/resources/res_model.h>
#include <dmsdk/gamesys/resources/res_rig_scene.h>
#include <dmsdk/gamesys/resources/res_skeleton.h>
#include <dmsdk/gamesys/resources/res_meshset.h>
#include <dmsdk/gamesys/resources/res_animationset.h>
#include <dmsdk/gamesys/resources/res_material.h>
#include <dmsdk/gamesys/resources/res_texture.h>
#include <dmsdk/dlib/context_registry.h>
#include <gameobject/gameobject_ddf.h>
#include <algorithm>
#include <cmath>
#include <string>
#include <vector>

namespace {
const uint32_t MAX_BONES=128;
struct Resource {
    dmResource::HFactory factory;
    dmGameSystem::ModelResource* body;
    dmGameSystem::ModelResource* top;
    dmGameSystem::MaterialResource* material;
    std::string animation, top_path;
    Resource():body(0),top(0),material(0) {}
};
struct Context {
    dmRender::HRenderContext render;
    dmGraphics::HContext graphics;
    dmGraphics::HVertexDeclaration declaration;
};
struct Part {
    dmGameSystem::ModelResource* model;
    std::vector<uint32_t> bone_map;
    std::vector<dmRender::RenderObject> draws;
    dmRender::HNamedConstantBuffer constants;
    bool owned;
    Part():model(0),constants(0),owned(false) {}
};
struct Component {
    Resource* resource;
    dmResource::HFactory factory;
    dmGameObject::HInstance owner;
    dmVMath::Matrix4 local;
    dmRig::HRigInstance rig;
    Part body, top;
    bool enabled, added;
    uint32_t pose_version;
    Component():resource(0),rig(0),enabled(true),added(false),pose_version(0) {}
};
struct World {
    dmRig::HRigContext rig_context;
    std::vector<Component*> components;
};

bool Decode(const void* data,uint32_t size,std::string& body,std::string& top,std::string& animation,std::string& material) {
    dmGameObjectDDF::PrototypeDesc* envelope=0;
    if(dmDDF::LoadMessage(data,size,&envelope)!=dmDDF::RESULT_OK) return false;
    for(uint32_t i=0;i<envelope->m_Components.m_Count;++i) {
        auto& entry=envelope->m_Components[i];
        if(!strcmp(entry.m_Id,"body")) {
            body=entry.m_Component;
            for(uint32_t j=0;j<entry.m_Properties.m_Count;++j)
                if(!strcmp(entry.m_Properties[j].m_Id,"animation")) animation=entry.m_Properties[j].m_Value;
        } else if(!strcmp(entry.m_Id,"upper")) top=entry.m_Component;
        else if(!strcmp(entry.m_Id,"material")) material=entry.m_Component;
    }
    dmDDF::FreeMessage(envelope);
    return !body.empty()&&!material.empty();
}
void ReleaseResource(dmResource::HFactory factory,Resource* r) {
    if(r->body) dmResource::Release(factory,r->body);
    if(r->top) dmResource::Release(factory,r->top);
    if(r->material) dmResource::Release(factory,r->material);
    delete r;
}
dmResource::Result Preload(const dmResource::ResourcePreloadParams* p) {
    std::string body,top,animation,material;
    if(!Decode(p->m_Buffer,p->m_BufferSize,body,top,animation,material)) return dmResource::RESULT_FORMAT_ERROR;
    dmResource::PreloadHint(p->m_HintInfo,body.c_str());
    if(!top.empty()) dmResource::PreloadHint(p->m_HintInfo,top.c_str());
    dmResource::PreloadHint(p->m_HintInfo,material.c_str());
    return dmResource::RESULT_OK;
}
dmResource::Result ResourceCreate(const dmResource::ResourceCreateParams* p) {
    Resource* r=new Resource; r->factory=p->m_Factory; std::string body,material;
    if(!Decode(p->m_Buffer,p->m_BufferSize,body,r->top_path,r->animation,material)) { delete r; return dmResource::RESULT_FORMAT_ERROR; }
    dmResource::Result result=dmResource::Get(p->m_Factory,body.c_str(),(void**)&r->body);
    if(result==dmResource::RESULT_OK && !r->top_path.empty()) result=dmResource::Get(p->m_Factory,r->top_path.c_str(),(void**)&r->top);
    if(result==dmResource::RESULT_OK) result=dmResource::Get(p->m_Factory,material.c_str(),(void**)&r->material);
    if(result!=dmResource::RESULT_OK) { dmLogError("SharedCharacter resource dependency failed (%d)",result); ReleaseResource(p->m_Factory,r); return result; }
    dmResource::SetResource(p->m_Resource,r); return dmResource::RESULT_OK;
}
dmResource::Result ResourceDestroy(const dmResource::ResourceDestroyParams* p) {
    ReleaseResource(p->m_Factory,(Resource*)dmResource::GetResource(p->m_Resource)); return dmResource::RESULT_OK;
}
ResourceResult RegisterResource(HResourceTypeContext context,HResourceType type) {
    return (ResourceResult)dmResource::SetupType(context,type,0,Preload,ResourceCreate,0,ResourceDestroy,0);
}

void ClearPart(Component* c,Part& part) {
    if(part.constants) dmRender::DeleteNamedConstantBuffer(part.constants);
    if(part.owned && part.model) dmResource::Release(c->factory,part.model);
    part.model=0; part.constants=0; part.owned=false; part.bone_map.clear(); part.draws.clear();
}
bool SameMatrix(const dmVMath::Matrix4& a,const dmVMath::Matrix4& b) {
    for(int i=0;i<4;++i) for(int j=0;j<4;++j)
        if(std::fabs(a.getElem(i,j)-b.getElem(i,j))>0.0001f) return false;
    return true;
}
bool SetupPart(Component* c,Part& part,dmGameSystem::ModelResource* model,Context* context,std::string& error) {
    using namespace dmGameSystem;
    RigSceneResource* master=c->resource->body->m_RigScene;
    RigSceneResource* scene=model->m_RigScene;
    if(!master->m_SkeletonRes || !scene->m_SkeletonRes) { error="Both body and clothing require a skeleton resource"; return false; }
    const auto& bones=scene->m_MeshSetRes->m_MeshSet->m_BoneList;
    if(!bones.m_Count || bones.m_Count>MAX_BONES) { error="Supported bone palette size is 1..128"; return false; }
    std::vector<uint32_t> mapping;
    for(uint32_t i=0;i<bones.m_Count;++i) {
        uint32_t* master_index=master->m_SkeletonRes->m_BoneIndices.Get(bones[i]);
        uint32_t* own_index=scene->m_SkeletonRes->m_BoneIndices.Get(bones[i]);
        if(!master_index || !own_index) { error="Clothing bone is missing from character skeleton"; return false; }
        if(!SameMatrix(master->m_BindPose[*master_index].m_ModelToLocal,scene->m_BindPose[*own_index].m_ModelToLocal)) {
            error="Clothing bind pose differs from character; export both from the same Blender armature"; return false;
        }
        uint32_t mp=master->m_BindPose[*master_index].m_ParentIndex,op=scene->m_BindPose[*own_index].m_ParentIndex;
        auto& mb=master->m_SkeletonRes->m_Skeleton->m_Bones;
        auto& ob=scene->m_SkeletonRes->m_Skeleton->m_Bones;
        if((mp<mb.m_Count)!=(op<ob.m_Count) || (mp<mb.m_Count && mb[mp].m_Id!=ob[op].m_Id)) {
            error="Clothing bone hierarchy differs from character"; return false;
        }
        mapping.push_back(*master_index);
    }
    for(uint32_t i=0;i<model->m_Meshes.Size();++i) {
        const MeshInfo& mesh=model->m_Meshes[i];
        if(mesh.m_Buffers->m_RigModelVertexFormat!=RIG_MODEL_VERTEX_FORMAT_SKINNED ||
           mesh.m_Mesh->m_MorphTargetCount || mesh.m_Mesh->m_MaterialIndex>=model->m_Materials.Size()) {
            error="SharedCharacter currently requires skinned triangle meshes without morph targets"; return false;
        }
    }
    part.model=model; part.bone_map.swap(mapping); part.constants=dmRender::NewNamedConstantBuffer();
    part.draws.resize(model->m_Meshes.Size());
    for(uint32_t i=0;i<model->m_Meshes.Size();++i) {
        const MeshInfo& mesh=model->m_Meshes[i];
        const MaterialInfo& material=model->m_Materials[mesh.m_Mesh->m_MaterialIndex];
        dmRender::RenderObject& draw=part.draws[i]; draw.Init();
        draw.m_Material=c->resource->material->m_Material;
        draw.m_VertexBuffer=mesh.m_Buffers->m_VertexBuffer;
        draw.m_VertexDeclaration=context->declaration;
        draw.m_IndexBuffer=mesh.m_Buffers->m_IndexBuffer;
        draw.m_IndexType=mesh.m_Buffers->m_IndexBufferElementType;
        draw.m_VertexCount=mesh.m_Buffers->m_IndexCount;
        draw.m_PrimitiveType=dmGraphics::PRIMITIVE_TRIANGLES;
        draw.m_ConstantBuffer=part.constants;
        for(uint32_t j=0;j<material.m_TexturesCount;++j) {
            uint32_t unit=dmRender::GetMaterialSamplerUnit(draw.m_Material,material.m_Textures[j].m_SamplerNameHash);
            if(unit<dmRender::RenderObject::MAX_TEXTURE_COUNT && material.m_Textures[j].m_Texture)
                draw.m_Textures[unit]=material.m_Textures[j].m_Texture->m_Texture;
        }
    }
    return true;
}

dmGameObject::CreateResult NewWorld(const dmGameObject::ComponentNewWorldParams& p) {
    World* world=new World; dmRig::NewContextParams params={}; params.m_MaxRigInstanceCount=256;
    if(dmRig::NewContext(params,&world->rig_context)!=dmRig::RESULT_OK) { delete world; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR; }
    *p.m_World=world; return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult DeleteWorld(const dmGameObject::ComponentDeleteWorldParams& p) {
    World* world=(World*)p.m_World; dmRig::DeleteContext(world->rig_context); delete world; return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult Create(const dmGameObject::ComponentCreateParams& p) {
    Component* c=new Component; c->resource=(Resource*)p.m_Resource; c->owner=p.m_Instance;
    c->factory=c->resource->factory;
    dmTransform::Transform local; local.SetTranslation(dmVMath::Vector3(p.m_Position)); local.SetRotation(p.m_Rotation); local.SetScale(p.m_Scale);
    c->local=dmTransform::ToMatrix4(local); std::string error;
    Context* context=(Context*)p.m_Context;
    if(!SetupPart(c,c->body,c->resource->body,context,error) || (c->resource->top && !SetupPart(c,c->top,c->resource->top,context,error))) {
        dmLogError("SharedCharacter: %s",error.c_str()); ClearPart(c,c->top); ClearPart(c,c->body); delete c; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR;
    }
    auto* scene=c->resource->body->m_RigScene;
    dmRig::InstanceCreateParams params={};
    params.m_BindPose=&scene->m_BindPose; params.m_Skeleton=scene->m_SkeletonRes->m_Skeleton;
    params.m_BoneIndices=&scene->m_SkeletonRes->m_BoneIndices;
    params.m_MeshSet=scene->m_MeshSetRes->m_MeshSet;
    params.m_AnimationSet=scene->m_AnimationSetRes ? scene->m_AnimationSetRes->m_AnimationSet : 0;
    params.m_DefaultAnimation=c->resource->animation.empty()?0:dmHashString64(c->resource->animation.c_str());
    params.m_ForceAnimatePose=true;
    World* world=(World*)p.m_World;
    if(dmRig::InstanceCreate(world->rig_context,params,&c->rig)!=dmRig::RESULT_OK) {
        ClearPart(c,c->top); ClearPart(c,c->body); delete c; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR;
    }
    dmRig::SetEnabled(c->rig,false);
    world->components.push_back(c); *p.m_UserData=(uintptr_t)c; return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult Destroy(const dmGameObject::ComponentDestroyParams& p) {
    Component* c=(Component*)*p.m_UserData; World* world=(World*)p.m_World;
    world->components.erase(std::find(world->components.begin(),world->components.end(),c));
    dmRig::InstanceDestroy(world->rig_context,c->rig); ClearPart(c,c->body); ClearPart(c,c->top); delete c;
    return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult AddToUpdate(const dmGameObject::ComponentAddToUpdateParams& p) {
    Component* c=(Component*)*p.m_UserData; c->added=true; dmRig::SetEnabled(c->rig,c->enabled); return dmGameObject::CREATE_RESULT_OK;
}
void* Get(const dmGameObject::ComponentGetParams& p) { return (void*)p.m_UserData; }
dmGameObject::UpdateResult Message(const dmGameObject::ComponentOnMessageParams& p) {
    Component* c=(Component*)*p.m_UserData;
    if(p.m_Message->m_Id==dmHashString64("enable")) c->enabled=true;
    if(p.m_Message->m_Id==dmHashString64("disable")) c->enabled=false;
    dmRig::SetEnabled(c->rig,c->enabled&&c->added); return dmGameObject::UPDATE_RESULT_OK;
}
dmGameObject::UpdateResult Update(const dmGameObject::ComponentsUpdateParams& p,dmGameObject::ComponentsUpdateResult&) {
    World* world=(World*)p.m_World; dmRig::Update(world->rig_context,p.m_UpdateContext->m_DT);
    for(Component* c:world->components) if(c->added&&c->enabled) ++c->pose_version;
    return dmGameObject::UPDATE_RESULT_OK;
}
void Dispatch(const dmRender::RenderListDispatchParams& p) {
    if(p.m_Operation!=dmRender::RENDER_LIST_OPERATION_BATCH) return;
    for(uint32_t* i=p.m_Begin;i!=p.m_End;++i) dmRender::AddToRender(p.m_Context,(dmRender::RenderObject*)p.m_Buf[*i].m_UserData);
}
void DrawPart(Component* c,Part& part,Context* context,dmRender::HRenderListDispatch dispatch) {
    if(!part.model) return;
    dmArray<dmRig::BonePose>* pose=dmRig::GetPose(c->rig);
    dmVMath::Vector4 palette[MAX_BONES*4];
    for(uint32_t i=0;i<part.bone_map.size();++i) {
        uint32_t bone=part.bone_map[i];
        // Compute from the shared world pose; no second animation instance exists.
        dmVMath::Matrix4 matrix=dmTransform::ToMatrix4((*pose)[bone].m_World)*c->resource->body->m_RigScene->m_BindPose[bone].m_ModelToLocal;
        for(uint32_t j=0;j<4;++j) palette[i*4+j]=matrix.getCol(j);
    }
    dmRender::SetNamedConstant(part.constants,dmHashString64("bones"),palette,(uint32_t)part.bone_map.size()*4);
    dmVMath::Matrix4 world=dmGameObject::GetWorldMatrix(c->owner)*c->local;
    for(uint32_t i=0;i<part.draws.size();++i) {
        dmRender::RenderObject& draw=part.draws[i];
        draw.m_WorldTransform=world*dmTransform::ToMatrix4(part.model->m_Meshes[i].m_Model->m_Local);
        dmRender::RenderListEntry* entry=dmRender::RenderListAlloc(context->render,1);
        entry->m_WorldPosition=dmVMath::Point3(draw.m_WorldTransform.getTranslation()); entry->m_UserData=(uint64_t)&draw;
        entry->m_TagListKey=dmRender::GetMaterialTagListKey(draw.m_Material); entry->m_BatchKey=0;
        entry->m_MajorOrder=dmRender::RENDER_ORDER_WORLD; entry->m_Order=0; entry->m_MinorOrder=0; entry->m_Dispatch=dispatch;
        dmRender::RenderListSubmit(context->render,entry,entry+1);
    }
}
dmGameObject::UpdateResult Render(const dmGameObject::ComponentsRenderParams& p) {
    Context* context=(Context*)p.m_Context;
    auto dispatch=dmRender::RenderListMakeDispatch(context->render,Dispatch,0);
    for(Component* c:((World*)p.m_World)->components) if(c->enabled&&c->added) {
        DrawPart(c,c->body,context,dispatch); DrawPart(c,c->top,context,dispatch);
    }
    return dmGameObject::UPDATE_RESULT_OK;
}
Context* g_Context=0;
dmGameObject::Result RegisterComponent(const dmGameObject::ComponentTypeCreateCtx* p,dmGameObject::ComponentType* type) {
    Context* c=new Context; auto registry=dmGameObject::ComponentGetContextRegistry(p);
    c->render=(dmRender::HRenderContext)ContextRegistryGet(registry,RENDER_CONTEXT_NAME);
    c->graphics=(dmGraphics::HContext)ContextRegistryGet(registry,GRAPHICS_CONTEXT_NAME);
    auto streams=dmGraphics::NewVertexStreamDeclaration(c->graphics);
    const char* names[]={"position","normal","tangent","color","texcoord0","texcoord1","bone_weights","bone_indices"};
    int sizes[]={3,3,4,4,2,2,4,4};
    for(int i=0;i<8;++i) dmGraphics::AddVertexStream(streams,names[i],sizes[i],dmGraphics::TYPE_FLOAT,false);
    c->declaration=dmGraphics::NewVertexDeclaration(c->graphics,streams); dmGraphics::DeleteVertexStreamDeclaration(streams);
    g_Context=c;
    dmGameObject::ComponentTypeSetContext(type,c); dmGameObject::ComponentTypeSetHasUserData(type,true);
    dmGameObject::ComponentTypeSetReadsTransforms(type,true);
    dmGameObject::ComponentTypeSetNewWorldFn(type,NewWorld); dmGameObject::ComponentTypeSetDeleteWorldFn(type,DeleteWorld);
    dmGameObject::ComponentTypeSetCreateFn(type,Create); dmGameObject::ComponentTypeSetDestroyFn(type,Destroy);
    dmGameObject::ComponentTypeSetAddToUpdateFn(type,AddToUpdate); dmGameObject::ComponentTypeSetGetFn(type,Get);
    dmGameObject::ComponentTypeSetOnMessageFn(type,Message); dmGameObject::ComponentTypeSetUpdateFn(type,Update);
    dmGameObject::ComponentTypeSetRenderFn(type,Render); return dmGameObject::RESULT_OK;
}
dmGameObject::Result UnregisterComponent(const dmGameObject::ComponentTypeCreateCtx*,dmGameObject::ComponentType* type) {
    Context* c=(Context*)dmGameObject::ComponentTypeGetContext(type); dmGraphics::DeleteVertexDeclaration(c->declaration); delete c; g_Context=0;
    return dmGameObject::RESULT_OK;
}
Component* Check(lua_State* L) {
    dmGameObject::HComponent c; dmScript::GetComponentFromLua(L,1,"sharedcharacterc",0,&c,0); return (Component*)c;
}
int Play(lua_State* L) {
    Component* c=Check(L); dmhash_t animation=dmScript::CheckHashOrString(L,2);
    auto result=dmRig::PlayAnimation(c->rig,animation,dmRig::PLAYBACK_LOOP_FORWARD,(float)luaL_optnumber(L,3,0),0,(float)luaL_optnumber(L,4,1));
    if(result!=dmRig::RESULT_OK) return luaL_error(L,"SharedCharacter: animation could not be played (%d)",result);
    return 0;
}
int Rate(lua_State* L) { dmRig::SetPlaybackRate(Check(L)->rig,(float)luaL_checknumber(L,2)); return 0; }
int Cursor(lua_State* L) { dmRig::SetCursor(Check(L)->rig,(float)luaL_checknumber(L,2),true); return 0; }
int Clothing(lua_State* L) {
    Component* c=Check(L);
    if(strcmp(luaL_checkstring(L,2),"upper")) return luaL_error(L,"SharedCharacter: supported slot is 'upper'");
    if(lua_isnoneornil(L,3)) { ClearPart(c,c->top); return 0; }
    const char* path=luaL_checkstring(L,3); dmGameSystem::ModelResource* model=0;
    std::string compiled(path);
    if(compiled.size()<7 || compiled.substr(compiled.size()-7)!=".modelc") return luaL_error(L,"Expected a compiled .modelc resource path");
    if(dmResource::Get(c->factory,path,(void**)&model)!=dmResource::RESULT_OK) return luaL_error(L,"Cannot load clothing: %s",path);
    Part candidate; std::string error;
    if(!SetupPart(c,candidate,model,g_Context,error)) { dmResource::Release(c->factory,model); return luaL_error(L,"%s",error.c_str()); }
    candidate.owned=true; ClearPart(c,c->top); std::swap(c->top,candidate); return 0;
}
int Bone(lua_State* L) {
    Component* c=Check(L); auto* index=c->resource->body->m_RigScene->m_SkeletonRes->m_BoneIndices.Get(dmScript::CheckHashOrString(L,2));
    if(!index) return luaL_error(L,"Unknown character bone");
    dmVMath::Matrix4 transform=dmTransform::ToMatrix4((*dmRig::GetPose(c->rig))[*index].m_World);
    if(lua_toboolean(L,3)) transform=dmGameObject::GetWorldMatrix(c->owner)*c->local*transform;
    dmScript::PushMatrix4(L,transform); return 1;
}
int Stats(lua_State* L) {
    Component* c=Check(L); lua_newtable(L);
    const char* names[]={"rig_instances","bones","clothing_count","pose_version","body_draws","clothing_draws","cursor"};
    double values[]={1.,double(dmRig::GetBoneCount(c->rig)),c->top.model?1.:0.,double(c->pose_version),double(c->body.draws.size()),double(c->top.draws.size()),dmRig::GetCursor(c->rig,true)};
    for(int i=0;i<7;++i) { lua_pushnumber(L,values[i]); lua_setfield(L,-2,names[i]); }
    return 1;
}
const luaL_reg METHODS[]={{"play",Play},{"set_playback_rate",Rate},{"set_cursor",Cursor},{"set_clothing",Clothing},{"get_bone",Bone},{"get_stats",Stats},{0,0}};
dmExtension::Result Initialize(dmExtension::Params* p) { luaL_register(p->m_L,"shared_character",METHODS); lua_pop(p->m_L,1); return dmExtension::RESULT_OK; }
}
DM_DECLARE_RESOURCE_TYPE(SharedCharacterResource,"sharedcharacterc",RegisterResource,0);
DM_DECLARE_COMPONENT_TYPE(SharedCharacterComponent,"sharedcharacterc",RegisterComponent,UnregisterComponent);
DM_DECLARE_EXTENSION(SharedCharacter,"SharedCharacter",0,0,Initialize,0,0,0);
