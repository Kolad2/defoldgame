package com.dynamo.bob.pipeline;

import com.dynamo.bob.*;
import com.dynamo.bob.fs.IResource;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.*;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;
import com.dynamo.gameobject.proto.GameObject.PrototypeDesc;
import com.dynamo.gameobject.proto.GameObject.ComponentDesc;
import com.dynamo.gameobject.proto.GameObject.PropertyDesc;
import com.dynamo.gameobject.proto.GameObject.PropertyType;

/** The ordinary Model builder still imports GLB, skeleton, animation and textures. */
@BuilderParams(name="SharedCharacter", inExts={".sharedcharacter"}, outExt=".sharedcharacterc")
public class SharedCharacterBuilder extends Builder {
    @Override public void signature(MessageDigest digest) {
        super.signature(digest);
        digest.update("shared-character-prototype-envelope-v1".getBytes(StandardCharsets.UTF_8));
    }
    public SharedCharacterBuilder() {
        // Use Defold's dependency envelope so archive/live-update walkers see all resources.
        // These entries are decoded as data by our resource loader; no game objects are created.
        ProtoBuilder.addMessageClass(".sharedcharacterc", PrototypeDesc.class);
    }
    public static byte[] compile(String body, String top, String animation, String material) {
        PrototypeDesc.Builder result=PrototypeDesc.newBuilder();
        result.addComponents(ComponentDesc.newBuilder().setId("body").setComponent(body)
            .addProperties(PropertyDesc.newBuilder().setId("animation").setValue(animation).setType(PropertyType.PROPERTY_TYPE_HASH)));
        if (!top.isEmpty()) result.addComponents(ComponentDesc.newBuilder().setId("upper").setComponent(top));
        result.addComponents(ComponentDesc.newBuilder().setId("material").setComponent(material));
        return result.build().toByteArray();
    }
    @Override public Task create(IResource input) throws IOException, CompileExceptionError {
        JsonNode config=new ObjectMapper().readTree(input.getContent());
        Task.TaskBuilder<?> task=Task.newBuilder(this).setName(params.name()).addInput(input)
            .addOutput(input.changeExt(params.outExt()));
        for (String field : new String[]{"body","top"}) {
            String path=config.path(field).asText("");
            if (path.isEmpty() && field.equals("top")) continue;
            if (!path.startsWith("/") || !path.endsWith(".model"))
                throw new CompileExceptionError(input,0,field+" must reference a .model resource");
            createSubTask(project.getResource(path),task);
        }
        createSubTask(project.getResource("/extensions/shared_character/resources/shared_skin.material"),task);
        return task.build();
    }
    @Override public void build(Task task) throws IOException, CompileExceptionError {
        JsonNode config=new ObjectMapper().readTree(task.input(0).getContent());
        String body=config.path("body").asText(),top=config.path("top").asText("");
        task.output(0).setContent(compile(body+"c",top.isEmpty()?"":top+"c",config.path("animation").asText(""),"/extensions/shared_character/resources/shared_skin.materialc"));
    }
}
