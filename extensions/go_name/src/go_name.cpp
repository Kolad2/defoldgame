#include <dmsdk/extension/extension.hpp>
#include <dmsdk/engine/extension.h>
#include <dmsdk/dlib/hash.h>
#include <dmsdk/gamesys/script.h>

namespace {

dmhash_t g_NameComponent;
dmhash_t g_TypeComponent;
dmhash_t g_TextProperty;

int GetText(lua_State* L, dmhash_t component, const char* function_name, const char* component_name) {
    dmGameObject::HGameObject instance = lua_isnoneornil(L, 1)
        ? dmScript::CheckGOInstance(L)
        : dmScript::CheckGOInstance(L, 1);

    const char* text = 0;
    dmGameObject::PropertyResult result = dmGameObject::GetPropertyAsText(
        instance, component, g_TextProperty, &text);
    if (result == dmGameObject::PROPERTY_RESULT_COMP_NOT_FOUND) {
        lua_pushnil(L);
        return 1;
    }
    if (result != dmGameObject::PROPERTY_RESULT_OK) {
        return luaL_error(L, "go.%s: cannot read %s.text (property result %d)", function_name, component_name, result);
    }

    lua_pushstring(L, text);
    return 1;
}

int GetName(lua_State* L) {
    return GetText(L, g_NameComponent, "get_name", "goname");
}

int GetType(lua_State* L) {
    return GetText(L, g_TypeComponent, "get_type", "gotype");
}

const luaL_reg METHODS[] = {
    {"get_name", GetName},
    {"get_type", GetType},
    {0, 0}
};

dmExtension::Result Initialize(dmExtension::Params* params) {
    g_NameComponent = dmHashString64("goname");
    g_TypeComponent = dmHashString64("gotype");
    g_TextProperty = dmHashString64("text");
    luaL_register(params->m_L, "go", METHODS);
    lua_pop(params->m_L, 1);
    return dmExtension::RESULT_OK;
}

}

DM_DECLARE_EXTENSION(GOName, "GOName", 0, 0, Initialize, 0, 0, 0);
