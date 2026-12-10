components {
  id: "collisionobject"
  component: "/objects/locations/location_building_1/ground/ground_area.collisionobject"
}
components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"walkable_area\",\"display_in_tree\":true}"
}
embedded_components {
  id: "gotype"
  type: "gotype"
  data: "{\"type\":\"Area\",\"display_in_tree\":true}"
}
