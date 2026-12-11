components {
  id: "room"
  component: "/objects/locations/bar/bar.model"
}
components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "ground_attach"
  type: "boneattachment"
  data: "{\"source\":\"\\/objects\\/locations\\/bar\\/ground\\/ground.collection\",\"id-prefix\":\"\"}\n"
  ""
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"bar\",\"display_in_tree\":true}"
}
embedded_components {
  id: "gotype"
  type: "gotype"
  data: "{\"type\":\"Location\",\"display_in_tree\":true}"
}
embedded_components {
  id: "navmesh"
  type: "navmesh"
  data: "{\"source\":\"\\/assets\\/locations\\/bar\\/bar.navmesh.bin\",\"color\":[0.0,0.75,0.95,1.0],\"show-surface\":true,\"show-edges\":true,\"surface-opacity\":0.22,\"height-offset\":0.03,\"x-ray\":false}\n"
  ""
}
