package com.dynamo.bob.pipeline;

import com.dynamo.bob.*;
import com.dynamo.bob.fs.IResource;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.Set;
import com.dynamo.gameobject.proto.GameObject.PrototypeDesc;
import com.dynamo.gameobject.proto.GameObject.ComponentDesc;
import com.dynamo.gameobject.proto.GameObject.PropertyDesc;
import com.dynamo.gameobject.proto.GameObject.PropertyType;

/** Source owns the rig; parts are ordinary Model resources rendered with its pose. */
@BuilderParams(name="SharedCharacter", inExts={".sharedcharacter"}, outExt=".sharedcharacterc")
public class SharedCharacterBuilder extends Builder {
    private static final String MATERIAL="/extensions/shared_character/resources/shared_skin.material";
    @Override public void signature(MessageDigest digest) {
        super.signature(digest);
        digest.update("shared-character-source-parts-v2".getBytes(StandardCharsets.UTF_8));
    }
    public SharedCharacterBuilder() {
        // Dependency envelope only. These entries never instantiate game objects.
        ProtoBuilder.addMessageClass(".sharedcharacterc", PrototypeDesc.class);
    }
    public static byte[] compile(String source, String[] ids, String[] models, String animation, String material) {
        if(ids.length!=models.length) throw new IllegalArgumentException("Part IDs and models must have equal lengths");
        PrototypeDesc.Builder result=PrototypeDesc.newBuilder();
        result.addComponents(ComponentDesc.newBuilder().setId("source").setComponent(source)
            .addProperties(PropertyDesc.newBuilder().setId("animation").setValue(animation).setType(PropertyType.PROPERTY_TYPE_HASH)));
        Set<String> unique=new HashSet<>();
        for(int i=0;i<ids.length;++i) {
            if(!ids[i].matches("[A-Za-z0-9_-]+")||!unique.add(ids[i]))
                throw new IllegalArgumentException("Part IDs must be unique and contain only letters, digits, '_' or '-': "+ids[i]);
            result.addComponents(ComponentDesc.newBuilder().setId("part:"+ids[i]).setComponent(models[i]));
        }
        result.addComponents(ComponentDesc.newBuilder().setId("material").setComponent(material));
        return result.build().toByteArray();
    }
    private JsonNode config(IResource input) throws IOException, CompileExceptionError {
        JsonNode data=new ObjectMapper().readTree(input.getContent());
        if(data==null||!data.isObject()) throw new CompileExceptionError(input,0,"Expected a Shared Character JSON object");
        modelPath(input,data.path("source"),"source");
        if(!data.path("parts").isArray()) throw new CompileExceptionError(input,0,"parts must be an array of {id, model} entries");
        if(data.has("animation")&&!data.get("animation").isTextual()) throw new CompileExceptionError(input,0,"animation must be a string");
        Set<String> ids=new HashSet<>();
        for(JsonNode part:data.path("parts")) {
            String id=part.path("id").asText("");
            if(!part.path("id").isTextual()||!id.matches("[A-Za-z0-9_-]+")||!ids.add(id))
                throw new CompileExceptionError(input,0,"Part IDs must be unique and contain only letters, digits, '_' or '-': "+id);
            modelPath(input,part.path("model"),"Part '"+id+"'");
        }
        return data;
    }
    private static String modelPath(IResource input,JsonNode value,String field) throws CompileExceptionError {
        String path=value.asText("");
        if(!value.isTextual()||!path.startsWith("/")||!path.endsWith(".model"))
            throw new CompileExceptionError(input,0,field+" must reference a .model resource");
        return path;
    }
    @Override public Task create(IResource input) throws IOException, CompileExceptionError {
        JsonNode data=config(input);
        Task.TaskBuilder<?> task=Task.newBuilder(this).setName(params.name()).addInput(input)
            .addOutput(input.changeExt(params.outExt()));
        Set<String> dependencies=new HashSet<>();
        dependencies.add(data.path("source").asText());
        for(JsonNode part:data.path("parts")) dependencies.add(part.path("model").asText());
        dependencies.add(MATERIAL);
        for(String path:dependencies) createSubTask(project.getResource(path),task);
        return task.build();
    }
    @Override public void build(Task task) throws IOException, CompileExceptionError {
        JsonNode data=config(task.input(0)),parts=data.path("parts");
        String[] ids=new String[parts.size()],models=new String[parts.size()];
        for(int i=0;i<parts.size();++i) {
            ids[i]=parts.get(i).path("id").asText(); models[i]=parts.get(i).path("model").asText()+"c";
        }
        task.output(0).setContent(compile(data.path("source").asText()+"c",ids,models,data.path("animation").asText(""),MATERIAL+"c"));
    }
}
