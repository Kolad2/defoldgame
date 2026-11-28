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

/** Compiles metadata into a script resource with one native text property. */
@BuilderParams(name="StringMeta", inExts={".stringmeta"}, outExt=".scriptc")
public class StringMetaBuilder extends Builder {
    public static byte[] compileText(String text) {
        if (text.indexOf('\0') >= 0) {
            throw new IllegalArgumentException("StringMeta text cannot contain a NUL character.");
        }
        PropertyDeclarationEntry entry = PropertyDeclarationEntry.newBuilder()
            .setKey("text").setId(MurmurHash.hash64("text")).setIndex(0)
            .setValueLength(text.getBytes(StandardCharsets.UTF_8).length).build();
        PropertyDeclarations properties = PropertyDeclarations.newBuilder()
            .addTextEntries(entry).addStringValues(text).build();
        return LuaModule.newBuilder()
            .setSource(LuaSource.newBuilder().setFilename("@stringmeta")
                .setScript(ByteString.copyFromUtf8("-- StringMeta: text property, no callbacks.\n")))
            .setProperties(properties).build().toByteArray();
    }

    @Override public Task create(IResource input) {
        return Task.newBuilder(this).setName(params.name()).addInput(input)
            .addOutput(input.changeExt(params.outExt())).build();
    }

    @Override public void build(Task task) throws IOException, CompileExceptionError {
        String text = new String(task.input(0).getContent(), StandardCharsets.UTF_8);
        try {
            task.output(0).setContent(compileText(text));
        } catch (IllegalArgumentException error) {
            throw new CompileExceptionError(task.input(0), 0, error.getMessage());
        }
    }
}
