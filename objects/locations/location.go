components {
  id: "room"
  component: "/objects/locations/bar.model"
}
components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "ground_attach"
  type: "boneattachment"
  data: "{\"source\":\"\\/objects\\/locations\\/ground\\/ground.collection\",\"id-prefix\":\"\"}\n"
  ""
}
embedded_components {
  id: "name"
  type: "goname"
  data: "{\"name\":\"location\",\"display_in_tree\":true}"
}
