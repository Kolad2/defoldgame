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
#include <map>
#include <string>
#include <vector>

namespace {
const uint32_t MAX_BONES=128;
struct PartResource {
    std::string id, path;
    dmGameSystem::ModelResource* model;
    PartResource():model(0) {}
};
struct Resource {
    dmResource::HFactory factory;
    dmGameSystem::ModelResource* source;
    std::vector<PartResource> parts;
    dmGameSystem::MaterialResource* material;
    std::string animation;
    Resource():source(0),material(0) {}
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
    std::vector<dmRender::HRenderItem> render_items;
    dmRender::HNamedConstantBuffer constants;
    bool owned;
    Part():model(0),constants(0),owned(false) {}
};
struct Component {
    Resource* resource;
    dmResource::HFactory factory;
    dmRender::HRenderContext render;
    dmRender::HRenderItemDispatch dispatch;
    dmGameObject::HInstance owner;
    dmVMath::Matrix4 local;
    dmRig::HRigInstance rig;
    std::map<std::string,Part> parts;
    bool enabled, added;
    uint32_t pose_version;
    Component():resource(0),rig(0),enabled(true),added(false),pose_version(0) {}
};
struct World {
    dmRig::HRigContext rig_context;
    dmRender::HRenderContext render;
    dmRender::HRenderItemDispatch dispatch;
    std::vector<Component*> components;
};
void Dispatch(const dmRender::RenderListDispatchParams& p);

bool ValidPartId(const std::string& id) {
    if(id.empty()) return false;
    for(char ch:id) if(!((ch>='a'&&ch<='z')||(ch>='A'&&ch<='Z')||(ch>='0'&&ch<='9')||ch=='_'||ch=='-')) return false;
    return true;
}
bool Decode(const void* data,uint32_t size,std::string& source,std::vector<PartResource>& parts,std::string& animation,std::string& material) {
    dmGameObjectDDF::PrototypeDesc* envelope=0;
    if(dmDDF::LoadMessage(data,size,&envelope)!=dmDDF::RESULT_OK) return false;
    for(uint32_t i=0;i<envelope->m_Components.m_Count;++i) {
        auto& entry=envelope->m_Components[i];
        if(!strcmp(entry.m_Id,"source")) {
            source=entry.m_Component;
            for(uint32_t j=0;j<entry.m_Properties.m_Count;++j)
                if(!strcmp(entry.m_Properties[j].m_Id,"animation")) animation=entry.m_Properties[j].m_Value;
        } else if(!strcmp(entry.m_Id,"material")) material=entry.m_Component;
        else if(!strncmp(entry.m_Id,"part:",5)) {
            PartResource part; part.id=entry.m_Id+5; part.path=entry.m_Component;
            bool duplicate=false;
            for(const auto& previous:parts) if(previous.id==part.id) duplicate=true;
            if(!ValidPartId(part.id)||part.path.empty()||duplicate) { dmDDF::FreeMessage(envelope); return false; }
            parts.push_back(part);
        }
    }
    dmDDF::FreeMessage(envelope);
    return !source.empty()&&!material.empty();
}
void ReleaseResource(dmResource::HFactory factory,Resource* r) {
    if(r->source) dmResource::Release(factory,r->source);
    for(auto& part:r->parts) if(part.model) dmResource::Release(factory,part.model);
    if(r->material) dmResource::Release(factory,r->material);
    delete r;
}
dmResource::Result Preload(const dmResource::ResourcePreloadParams* p) {
    std::string source,animation,material; std::vector<PartResource> parts;
    if(!Decode(p->m_Buffer,p->m_BufferSize,source,parts,animation,material)) return dmResource::RESULT_FORMAT_ERROR;
    dmResource::PreloadHint(p->m_HintInfo,source.c_str());
    for(const auto& part:parts) dmResource::PreloadHint(p->m_HintInfo,part.path.c_str());
    dmResource::PreloadHint(p->m_HintInfo,material.c_str());
    return dmResource::RESULT_OK;
}
bool ValidateSource(dmGameSystem::ModelResource* source,std::string& error);
bool ValidatePart(dmGameSystem::ModelResource* source,dmGameSystem::ModelResource* model,std::vector<uint32_t>& mapping,std::string& error);
dmResource::Result ResourceCreate(const dmResource::ResourceCreateParams* p) {
    Resource* r=new Resource; r->factory=p->m_Factory; std::string source,material,error;
    if(!Decode(p->m_Buffer,p->m_BufferSize,source,r->parts,r->animation,material)) { delete r; return dmResource::RESULT_FORMAT_ERROR; }
    dmResource::Result result=dmResource::Get(p->m_Factory,source.c_str(),(void**)&r->source);
    if(result==dmResource::RESULT_OK && !ValidateSource(r->source,error)) result=dmResource::RESULT_FORMAT_ERROR;
    for(auto& part:r->parts) {
        if(result!=dmResource::RESULT_OK) break;
        result=dmResource::Get(p->m_Factory,part.path.c_str(),(void**)&part.model);
        std::vector<uint32_t> mapping;
        if(result==dmResource::RESULT_OK && !ValidatePart(r->source,part.model,mapping,error)) {
            error="Part '"+part.id+"' ("+part.path+"): "+error;
            result=dmResource::RESULT_FORMAT_ERROR;
        }
    }
    if(result==dmResource::RESULT_OK) result=dmResource::Get(p->m_Factory,material.c_str(),(void**)&r->material);
    if(result!=dmResource::RESULT_OK) { dmLogError("SharedCharacter resource failed (%d): %s",result,error.c_str()); ReleaseResource(p->m_Factory,r); return result; }
    dmResource::SetResource(p->m_Resource,r); return dmResource::RESULT_OK;
}
dmResource::Result ResourceDestroy(const dmResource::ResourceDestroyParams* p) {
    ReleaseResource(p->m_Factory,(Resource*)dmResource::GetResource(p->m_Resource)); return dmResource::RESULT_OK;
}
ResourceResult RegisterResource(HResourceTypeContext context,HResourceType type) {
    return (ResourceResult)dmResource::SetupType(context,type,0,Preload,ResourceCreate,0,ResourceDestroy,0);
}

void ClearPart(Component* c,Part& part) {
    for(auto item:part.render_items) dmRender::DeleteRenderItem(c->render,item);
    part.render_items.clear();
    if(part.constants) dmRender::DeleteNamedConstantBuffer(part.constants);
    if(part.owned && part.model) dmResource::Release(c->factory,part.model);
    part.model=0; part.constants=0; part.owned=false; part.bone_map.clear(); part.draws.clear();
}
void ClearParts(Component* c) {
    for(auto& item:c->parts) ClearPart(c,item.second);
    c->parts.clear();
}
bool SameMatrix(const dmVMath::Matrix4& a,const dmVMath::Matrix4& b) {
    for(int i=0;i<4;++i) for(int j=0;j<4;++j)
        if(!std::isfinite(a.getElem(i,j))||!std::isfinite(b.getElem(i,j))||std::fabs(a.getElem(i,j)-b.getElem(i,j))>0.0001f) return false;
    return true;
}
bool ValidateSource(dmGameSystem::ModelResource* source,std::string& error) {
    auto* scene=source->m_RigScene;
    if(!scene||!scene->m_SkeletonRes||!scene->m_MeshSetRes||!scene->m_SkeletonRes->m_Skeleton->m_Bones.m_Count) {
        error="Source must contain a skeleton and bind pose"; return false;
    }
    if(scene->m_BindPose.Size()!=scene->m_SkeletonRes->m_Skeleton->m_Bones.m_Count) {
        error="Source bind pose does not match its skeleton"; return false;
    }
    return true;
}
bool ValidatePart(dmGameSystem::ModelResource* source,dmGameSystem::ModelResource* model,std::vector<uint32_t>& mapping,std::string& error) {
    using namespace dmGameSystem;
    RigSceneResource* master=source->m_RigScene;
    RigSceneResource* scene=model->m_RigScene;
    if(!scene||!scene->m_SkeletonRes||!scene->m_MeshSetRes) { error="Part requires a skinned model with a skeleton"; return false; }
    auto& mb=master->m_SkeletonRes->m_Skeleton->m_Bones;
    auto& ob=scene->m_SkeletonRes->m_Skeleton->m_Bones;
    if(scene->m_BindPose.Size()!=ob.m_Count) { error="Part bind pose does not match its skeleton"; return false; }
    // Check the full part hierarchy, including ancestors with no direct vertex weights.
    for(uint32_t own=0;own<ob.m_Count;++own) {
        const char* name=(ob[own].m_Name&&ob[own].m_Name[0])?ob[own].m_Name:dmHashReverseSafe64(ob[own].m_Id);
        uint32_t* matched=master->m_SkeletonRes->m_BoneIndices.Get(ob[own].m_Id);
        if(!matched) { error="Part bone '"+std::string(name)+"' is missing from Source"; return false; }
        if(!SameMatrix(master->m_BindPose[*matched].m_ModelToLocal,scene->m_BindPose[own].m_ModelToLocal)) {
            error="Part bind pose differs from Source at bone '"+std::string(name)+"'"; return false;
        }
        uint32_t mp=master->m_BindPose[*matched].m_ParentIndex,op=scene->m_BindPose[own].m_ParentIndex;
        if((mp<mb.m_Count)!=(op<ob.m_Count)||(mp<mb.m_Count&&mb[mp].m_Id!=ob[op].m_Id)) {
            error="Part bone hierarchy differs from Source at bone '"+std::string(name)+"'"; return false;
        }
    }
    const auto& bones=scene->m_MeshSetRes->m_MeshSet->m_BoneList;
    if(!bones.m_Count || bones.m_Count>MAX_BONES) { error="Supported bone palette size is 1..128"; return false; }
    mapping.clear();
    for(uint32_t i=0;i<bones.m_Count;++i) {
        uint32_t* master_index=master->m_SkeletonRes->m_BoneIndices.Get(bones[i]);
        uint32_t* own_index=scene->m_SkeletonRes->m_BoneIndices.Get(bones[i]);
        if(!master_index||!own_index) { error="Part palette references a missing skeleton bone"; return false; }
        mapping.push_back(*master_index);
    }
    if(!model->m_Meshes.Size()) { error="Part model has no meshes"; return false; }
    for(uint32_t i=0;i<model->m_Meshes.Size();++i) {
        const MeshInfo& mesh=model->m_Meshes[i];
        if(mesh.m_Buffers->m_RigModelVertexFormat!=RIG_MODEL_VERTEX_FORMAT_SKINNED ||
           mesh.m_Mesh->m_MorphTargetCount || mesh.m_Mesh->m_MaterialIndex>=model->m_Materials.Size()) {
            error="SharedCharacter currently requires skinned triangle meshes without morph targets"; return false;
        }
    }
    return true;
}
bool SetupPart(Component* c,Part& part,dmGameSystem::ModelResource* model,Context* context,std::string& error) {
    using namespace dmGameSystem;
    std::vector<uint32_t> mapping;
    if(!ValidatePart(c->resource->source,model,mapping,error)) return false;
    part.model=model; part.bone_map.swap(mapping); part.constants=dmRender::NewNamedConstantBuffer();
    part.draws.resize(model->m_Meshes.Size());
    for(uint32_t i=0;i<model->m_Meshes.Size();++i) {
        const MeshInfo& mesh=model->m_Meshes[i];
        const MaterialInfo& material=model->m_Materials[mesh.m_Mesh->m_MaterialIndex];
        dmRender::RenderObject& draw=part.draws[i]; draw.Init();
        draw.m_Material=c->resource->material->m_Material;
        // Defold 1.14.2 packs multiple meshes into shared vertex and index buffers.
        draw.m_VertexBuffer=mesh.m_Buffers->m_VertexBuffer;
        draw.m_VertexBufferOffsets[0]=mesh.m_Buffers->m_VertexBufferOffset;
        draw.m_VertexDeclaration=context->declaration;
        draw.m_IndexBuffer=mesh.m_Buffers->m_IndexBuffer;
        draw.m_IndexType=mesh.m_Buffers->m_IndexBufferElementType;
        draw.m_VertexStart=mesh.m_Buffers->m_IndexBufferOffset;
        draw.m_VertexCount=mesh.m_Buffers->m_IndexCount;
        draw.m_PrimitiveType=dmGraphics::PRIMITIVE_TRIANGLES;
        draw.m_ConstantBuffer=part.constants;
        for(uint32_t j=0;j<material.m_TexturesCount;++j) {
            uint32_t unit=dmRender::GetMaterialSamplerUnit(draw.m_Material,material.m_Textures[j].m_SamplerNameHash);
            if(unit<dmRender::RenderObject::MAX_TEXTURE_COUNT && material.m_Textures[j].m_Texture)
                draw.m_Textures[unit]=material.m_Textures[j].m_Texture->m_Texture;
        }
        // draws is sized once above; these addresses stay valid until ClearPart.
        auto item=dmRender::NewRenderItem(c->render,c->dispatch,(uint64_t)&draw);
        if(!item) { error="Could not allocate a character render item"; ClearPart(c,part); return false; }
        part.render_items.push_back(item);
        dmRender::SetMaterial(c->render,item,draw.m_Material);
        dmRender::SetOrder(c->render,item,dmRender::RENDER_ORDER_WORLD,0);
    }
    return true;
}

dmGameObject::CreateResult NewWorld(const dmGameObject::ComponentNewWorldParams& p) {
    World* world=new World; dmRig::NewContextParams params={}; params.m_MaxRigInstanceCount=256;
    if(dmRig::NewContext(params,&world->rig_context)!=dmRig::RESULT_OK) { delete world; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR; }
    world->render=((Context*)p.m_Context)->render;
    world->dispatch=dmRender::RegisterRenderListDispatch(world->render,Dispatch,0,0);
    if(!world->dispatch) { dmRig::DeleteContext(world->rig_context); delete world; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR; }
    *p.m_World=world; return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult DeleteWorld(const dmGameObject::ComponentDeleteWorldParams& p) {
    World* world=(World*)p.m_World;
    dmRender::UnregisterRenderListDispatch(world->render,world->dispatch);
    dmRig::DeleteContext(world->rig_context); delete world; return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult Create(const dmGameObject::ComponentCreateParams& p) {
    Component* c=new Component; c->resource=(Resource*)p.m_Resource; c->owner=p.m_Instance;
    c->factory=c->resource->factory;
    dmTransform::Transform local; local.SetTranslation(dmVMath::Vector3(p.m_Position)); local.SetRotation(p.m_Rotation); local.SetScale(p.m_Scale);
    c->local=dmTransform::ToMatrix4(local); std::string error;
    Context* context=(Context*)p.m_Context;
    World* world=(World*)p.m_World;
    c->render=context->render; c->dispatch=world->dispatch;
    for(const auto& part:c->resource->parts) {
        if(!SetupPart(c,c->parts[part.id],part.model,context,error)) {
            dmLogError("SharedCharacter part '%s': %s",part.id.c_str(),error.c_str()); ClearParts(c); delete c; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR;
        }
    }
    auto* scene=c->resource->source->m_RigScene;
    dmRig::InstanceCreateParams params={};
    params.m_BindPose=&scene->m_BindPose; params.m_Skeleton=scene->m_SkeletonRes->m_Skeleton;
    params.m_BoneIndices=&scene->m_SkeletonRes->m_BoneIndices;
    params.m_MeshSet=scene->m_MeshSetRes->m_MeshSet;
    params.m_AnimationSet=scene->m_AnimationSetRes ? scene->m_AnimationSetRes->m_AnimationSet : 0;
    params.m_DefaultAnimation=c->resource->animation.empty()?0:dmHashString64(c->resource->animation.c_str());
    params.m_ForceAnimatePose=true;
    if(dmRig::InstanceCreate(world->rig_context,params,&c->rig)!=dmRig::RESULT_OK) {
        ClearParts(c); delete c; return dmGameObject::CREATE_RESULT_UNKNOWN_ERROR;
    }
    dmRig::SetEnabled(c->rig,false);
    world->components.push_back(c); *p.m_UserData=(uintptr_t)c; return dmGameObject::CREATE_RESULT_OK;
}
dmGameObject::CreateResult Destroy(const dmGameObject::ComponentDestroyParams& p) {
    Component* c=(Component*)*p.m_UserData; World* world=(World*)p.m_World;
    world->components.erase(std::find(world->components.begin(),world->components.end(),c));
    dmRig::InstanceDestroy(world->rig_context,c->rig); ClearParts(c); delete c;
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
void DrawPart(Component* c,Part& part,Context* context) {
    if(!part.model) return;
    dmArray<dmRig::BonePose>* pose=dmRig::GetPose(c->rig);
    dmVMath::Vector4 palette[MAX_BONES*4];
    for(uint32_t i=0;i<part.bone_map.size();++i) {
        uint32_t bone=part.bone_map[i];
        // Compute from the shared world pose; no second animation instance exists.
        dmVMath::Matrix4 matrix=dmTransform::ToMatrix4((*pose)[bone].m_World)*c->resource->source->m_RigScene->m_BindPose[bone].m_ModelToLocal;
        for(uint32_t j=0;j<4;++j) palette[i*4+j]=matrix.getCol(j);
    }
    dmRender::SetNamedConstant(part.constants,dmHashString64("bones"),palette,(uint32_t)part.bone_map.size()*4);
    dmVMath::Matrix4 world=dmGameObject::GetWorldMatrix(c->owner)*c->local;
    for(uint32_t i=0;i<part.draws.size();++i) {
        dmRender::RenderObject& draw=part.draws[i];
        draw.m_WorldTransform=world*dmTransform::ToMatrix4(part.model->m_Meshes[i].m_Model->m_Local);
        auto item=part.render_items[i];
        dmRender::SetWorldTransform(context->render,item,draw.m_WorldTransform);
        dmRender::SetMaterial(context->render,item,draw.m_Material);
        dmRender::Enable(context->render,item,true);
    }
}
dmGameObject::UpdateResult Render(const dmGameObject::ComponentsRenderParams& p) {
    Context* context=(Context*)p.m_Context;
    World* world=(World*)p.m_World;
    for(Component* c:world->components) {
        for(auto& part:c->parts) {
            if(c->enabled&&c->added) DrawPart(c,part.second,context);
            else for(auto item:part.second.render_items) dmRender::Enable(context->render,item,false);
        }
    }
    dmRender::SubmitRenderListDispatch(context->render,world->dispatch);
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
bool LoadPart(Component* c,const char* path,dmGameSystem::ModelResource** model,std::string& error) {
    std::string compiled(path);
    if(compiled.size()<7||compiled.substr(compiled.size()-7)!=".modelc") { error="Expected a compiled .modelc resource path"; return false; }
    if(dmResource::Get(c->factory,path,(void**)model)!=dmResource::RESULT_OK) { error="Cannot load part: "+compiled; return false; }
    return true;
}
int SetPart(lua_State* L) {
    Component* c=Check(L);
    const char* id=luaL_checkstring(L,2);
    if(!ValidPartId(id)) return luaL_error(L,"Part ID must contain only letters, digits, '_' or '-' and must not be empty");
    if(lua_isnoneornil(L,3)) {
        auto found=c->parts.find(id);
        if(found!=c->parts.end()) { ClearPart(c,found->second); c->parts.erase(found); }
        return 0;
    }
    const char* path=luaL_checkstring(L,3);
    // Leave C++ scopes before lua_error (LuaJIT uses longjmp on Windows).
    bool ok=false;
    {
        dmGameSystem::ModelResource* model=0; Part candidate; std::string error;
        if(LoadPart(c,path,&model,error)) {
            if(SetupPart(c,candidate,model,g_Context,error)) {
                candidate.owned=true;
                Part& destination=c->parts[id]; ClearPart(c,destination); std::swap(destination,candidate); ok=true;
            } else dmResource::Release(c->factory,model);
        }
        if(!ok) lua_pushfstring(L,"SharedCharacter part '%s': %s",id,error.c_str());
    }
    return ok?0:lua_error(L);
}
int CheckPart(lua_State* L) {
    Component* c=Check(L); const char* path=luaL_checkstring(L,2);
    dmGameSystem::ModelResource* model=0; std::string error; std::vector<uint32_t> mapping;
    bool ok=LoadPart(c,path,&model,error);
    if(ok) { ok=ValidatePart(c->resource->source,model,mapping,error); dmResource::Release(c->factory,model); }
    lua_pushboolean(L,ok);
    if(ok) lua_pushnil(L); else lua_pushstring(L,error.c_str());
    return 2;
}
int Bone(lua_State* L) {
    Component* c=Check(L); auto* index=c->resource->source->m_RigScene->m_SkeletonRes->m_BoneIndices.Get(dmScript::CheckHashOrString(L,2));
    if(!index) return luaL_error(L,"Unknown character bone");
    dmVMath::Matrix4 transform=dmTransform::ToMatrix4((*dmRig::GetPose(c->rig))[*index].m_World);
    if(lua_toboolean(L,3)) transform=dmGameObject::GetWorldMatrix(c->owner)*c->local*transform;
    dmScript::PushMatrix4(L,transform); return 1;
}
int Stats(lua_State* L) {
    Component* c=Check(L); lua_newtable(L);
    uint32_t draws=0,body_draws=0;
    lua_newtable(L);
    for(const auto& part:c->parts) {
        uint32_t count=(uint32_t)part.second.draws.size(); draws+=count;
        if(part.first=="body") body_draws=count;
        lua_pushnumber(L,count); lua_setfield(L,-2,part.first.c_str());
    }
    lua_setfield(L,-2,"parts");
    const char* names[]={"rig_instances","bones","part_count","pose_version","draws","cursor","body_draws","clothing_draws","clothing_count"};
    double values[]={1.,double(dmRig::GetBoneCount(c->rig)),double(c->parts.size()),double(c->pose_version),double(draws),dmRig::GetCursor(c->rig,true),double(body_draws),double(draws-body_draws),double(c->parts.size()-c->parts.count("body"))};
    for(int i=0;i<9;++i) { lua_pushnumber(L,values[i]); lua_setfield(L,-2,names[i]); }
    return 1;
}
const luaL_reg METHODS[]={{"play",Play},{"set_playback_rate",Rate},{"set_cursor",Cursor},{"set_part",SetPart},{"check_part",CheckPart},{"set_clothing",SetPart},{"get_bone",Bone},{"get_stats",Stats},{0,0}};
dmExtension::Result Initialize(dmExtension::Params* p) { luaL_register(p->m_L,"shared_character",METHODS); lua_pop(p->m_L,1); return dmExtension::RESULT_OK; }
}
DM_DECLARE_RESOURCE_TYPE(SharedCharacterResource,"sharedcharacterc",RegisterResource,0);
DM_DECLARE_COMPONENT_TYPE(SharedCharacterComponent,"sharedcharacterc",RegisterComponent,UnregisterComponent);
DM_DECLARE_EXTENSION(SharedCharacter,"SharedCharacter",0,0,Initialize,0,0,0);
