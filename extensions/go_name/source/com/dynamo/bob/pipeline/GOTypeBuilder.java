package com.dynamo.bob.pipeline;

import com.dynamo.bob.Builder;
import com.dynamo.bob.BuilderParams;
import com.dynamo.bob.CompileExceptionError;
import com.dynamo.bob.Task;
import com.dynamo.bob.fs.IResource;
import com.dynamo.bob.util.MurmurHash;
import com.dynamo.lua.proto.Lua.LuaModule;
import com.dynamo.properties.proto.PropertiesProto.PropertyDeclarationEntry;
import com.dynamo.properties.proto.PropertiesProto.PropertyDeclarations;
import com.dynamo.script.proto.Lua.LuaSource;
import com.google.protobuf.ByteString;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import org.codehaus.jackson.JsonNode;
import org.codehaus.jackson.map.ObjectMapper;

/** GOType is stored as JSON, but compiles to the same text property as StringMeta. */
@BuilderParams(name="GOType", inExts={".gotype"}, outExt=".gotype.scriptc")
public class GOTypeBuilder extends Builder {
    public static byte[] compileText(String text) {
        if (text.indexOf('\0') >= 0) {
            throw new IllegalArgumentException("GOType type cannot contain a NUL character.");
        }
        PropertyDeclarationEntry entry = PropertyDeclarationEntry.newBuilder()
            .setKey("text").setId(MurmurHash.hash64("text")).setIndex(0)
            .setValueLength(text.getBytes(StandardCharsets.UTF_8).length).build();
        return LuaModule.newBuilder()
            .setSource(LuaSource.newBuilder().setFilename("@gotype")
                .setScript(ByteString.copyFromUtf8("-- GOType: text property, no callbacks.\n")))
            .setProperties(PropertyDeclarations.newBuilder().addTextEntries(entry).addStringValues(text))
            .build().toByteArray();
    }

    @Override public Task create(IResource input) {
        return Task.newBuilder(this).setName(params.name()).addInput(input)
            .addOutput(input.changeExt(params.outExt())).build();
    }

    @Override public void build(Task task) throws IOException, CompileExceptionError {
        try {
            JsonNode value = new ObjectMapper().readTree(new String(task.input(0).getContent(), StandardCharsets.UTF_8));
            if (value == null || !value.isObject()
                || (value.has("type") && !value.get("type").isTextual())
                || (value.has("display_in_tree") && !value.get("display_in_tree").isBoolean())) {
                throw new IllegalArgumentException("GOType requires a string type and a boolean display_in_tree.");
            }
            task.output(0).setContent(compileText(value.has("type") ? value.get("type").getTextValue() : ""));
        } catch (IllegalArgumentException | IOException error) {
            throw new CompileExceptionError(task.input(0), 0, error.getMessage());
        }
    }
}
