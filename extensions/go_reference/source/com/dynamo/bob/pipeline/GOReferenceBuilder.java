package com.dynamo.bob.pipeline;

import com.dynamo.bob.Builder;
import com.dynamo.bob.BuilderParams;
import com.dynamo.bob.CompileExceptionError;
import com.dynamo.bob.Task;
import com.dynamo.bob.fs.IResource;
import com.dynamo.bob.util.MurmurHash;
import com.dynamo.gameobject.proto.GameObject.CollectionDesc;
import com.dynamo.lua.proto.Lua.LuaModule;
import com.dynamo.properties.proto.PropertiesProto.PropertyDeclarationEntry;
import com.dynamo.properties.proto.PropertiesProto.PropertyDeclarations;
import com.dynamo.script.proto.Lua.LuaSource;
import com.google.protobuf.ByteString;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import org.codehaus.jackson.JsonNode;
import org.codehaus.jackson.map.ObjectMapper;

/** A soft reference. Only the source collection and its instance id are stored. */
@BuilderParams(name="GOReference", inExts={".goreference"}, outExt=".goreference.scriptc")
public class GOReferenceBuilder extends Builder {
    private static void addText(PropertyDeclarations.Builder properties, String key, String value) {
        properties.addTextEntries(PropertyDeclarationEntry.newBuilder()
            .setKey(key).setId(MurmurHash.hash64(key)).setIndex(properties.getStringValuesCount())
            .setValueLength(value.getBytes(StandardCharsets.UTF_8).length));
        properties.addStringValues(value);
    }

    public static byte[] compileReference(String collection, String objectId) {
        PropertyDeclarations.Builder properties = PropertyDeclarations.newBuilder();
        addText(properties, "collection", collection);
        addText(properties, "object_id", objectId);
        return LuaModule.newBuilder()
            .setSource(LuaSource.newBuilder().setFilename("@goreference")
                .setScript(ByteString.copyFromUtf8("-- GOReference\n")))
            .setProperties(properties).build().toByteArray();
    }

    private static JsonNode read(IResource input) throws IOException, CompileExceptionError {
        JsonNode data = new ObjectMapper().readTree(input.getContent());
        if (data == null || !data.path("collection").isTextual() || !data.path("object_id").isTextual())
            throw new CompileExceptionError(input, 0, "GOReference requires collection and object_id strings.");
        String path = data.get("collection").getTextValue();
        String id = data.get("object_id").getTextValue();
        // An unassigned prototype can receive both fields from a collection instance.
        if (path.isEmpty() && id.isEmpty()) return data;
        if (!path.startsWith("/") || !path.endsWith(".collection") || path.contains("/../")
                || path.indexOf('\0') >= 0 || path.contains("\\"))
            throw new CompileExceptionError(input, 0, "GOReference: select a .collection file.");
        if (!id.startsWith("/") || id.length() < 2 || id.indexOf('\0') >= 0)
            throw new CompileExceptionError(input, 0, "GOReference: select a game object in " + path);
        return data;
    }

    // Follow collection namespaces only. GO parents are unrelated to the instance path.
    // Depend on source files, never on built collections (references can form cycles).
    private int countMatches(Task.TaskBuilder<?> task, String path, String id)
            throws IOException, CompileExceptionError {
        IResource source = project.getResource(path);
        if (!source.exists())
            throw new CompileExceptionError(source, 0, "GOReference: collection not found: " + path);
        task.addInput(source);
        CollectionDesc.Builder collection = CollectionDesc.newBuilder();
        ProtoUtil.merge(source, collection);
        int matches = 0;
        for (var go : collection.getInstancesList())
            if (id.equals(go.getId())) matches++;
        for (var go : collection.getEmbeddedInstancesList())
            if (id.equals(go.getId())) matches++;
        for (var child : collection.getCollectionInstancesList()) {
            String prefix = child.getId() + "/";
            if (id.startsWith(prefix))
                matches += countMatches(task, child.getCollection(), id.substring(prefix.length()));
        }
        return matches;
    }

    @Override public Task create(IResource input) throws IOException, CompileExceptionError {
        JsonNode data = read(input);
        String path = data.get("collection").getTextValue();
        String id = data.get("object_id").getTextValue();
        var task = Task.newBuilder(this).setName(params.name()).addInput(input)
            .addOutput(input.changeExt(params.outExt()));
        if (!path.isEmpty() && countMatches(task, path, id.substring(1)) != 1)
            throw new CompileExceptionError(input, 0, "GOReference: missing or ambiguous object " + id + " in " + path);
        return task.build();
    }

    @Override public void build(Task task) throws IOException, CompileExceptionError {
        JsonNode data = read(task.input(0));
        task.output(0).setContent(compileReference(data.get("collection").getTextValue(),
                                                  data.get("object_id").getTextValue()));
    }
}
