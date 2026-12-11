components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"world\",\"display_in_tree\":true}"
}
embedded_components {
  id: "boneattachment"
  type: "boneattachment"
  data: "{\"source\":\"\\/objects\\/locations\\/location_building_1\\/location.collection\",\"id-prefix\":\"\"}\n"
  ""
}
embedded_components {
  id: "collectionfactory"
  type: "collectionfactory"
  data: "prototype: \"/scripts/world/location_resources.collection\"\n"
  "load_dynamically: true\n"
  "dynamic_prototype: true\n"
  ""
}
