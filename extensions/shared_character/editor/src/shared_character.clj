(ns editor.shared-character
  (:require [clojure.data.json :as json]
            [dynamo.graph :as g]
            [editor.build-target :as bt]
            [editor.defold-project :as project]
            [editor.geom :as geom]
            [editor.graph-util :as gu]
            [editor.resource :as resource]
            [editor.resource-node :as resource-node]
            [editor.scene :as scene]
            [editor.workspace :as workspace]))

(def ^:private compiler-class
  (delay (workspace/load-class! "com.dynamo.bob.pipeline.SharedCharacterBuilder")))
(defn- read-config [_ _ readable] (json/read-str (slurp readable) :key-fn keyword))
(defn- write-config [value] (str (json/write-str value) "\n"))
(g/defnk save-value [body top animation]
  {:body (or (resource/resource->proj-path body) "")
   :top (or (resource/resource->proj-path top) "") :animation animation})
(g/defnk preview [_node-id body-scene top-scene]
  {:node-id _node-id :aabb (or (:aabb body-scene) geom/empty-bounding-box)
   :children (cond-> []
               body-scene (conj (scene/claim-scene body-scene _node-id "body"))
               top-scene (conj (scene/claim-scene top-scene _node-id "top")))})
(defn- build-character [resource deps {:keys [body top material animation]}]
  (let [path (fn [r] (if r (resource/proj-path (get deps r)) ""))]
    {:resource resource
     :content (clojure.lang.Reflector/invokeStaticMethod ^Class @compiler-class "compile"
                (to-array [(path body) (path top) animation (path material)]))}))
(g/defnk targets [_node-id resource body body-build-targets top-build-targets material-build-targets animation]
  (if-not body
    (g/error-fatal "Choose the character Body model.")
    [(bt/with-content-hash
       {:node-id _node-id :resource (workspace/make-build-resource resource)
        :deps (concat body-build-targets top-build-targets material-build-targets)
        :build-fn build-character
        :user-data {:body (:resource (first body-build-targets))
                    :top (:resource (first top-build-targets))
                    :material (:resource (first material-build-targets)) :animation animation}})]))
(g/defnode SharedCharacterNode
  (inherits resource-node/ResourceNode)
  (property body resource/Resource
    (value (gu/passthrough body-resource))
    (set (fn [ctx self old new]
           (project/resource-setter ctx self old new [:resource :body-resource]
             [:build-targets :body-build-targets] [:scene :body-scene])))
    (dynamic edit-type (g/constantly {:type resource/Resource :ext "model"})))
  (property top resource/Resource
    (value (gu/passthrough top-resource))
    (set (fn [ctx self old new]
           (project/resource-setter ctx self old new [:resource :top-resource]
             [:build-targets :top-build-targets] [:scene :top-scene])))
    (dynamic edit-type (g/constantly {:type resource/Resource :ext "model"})))
  (property animation g/Str (default ""))
  (property material resource/Resource
    (value (gu/passthrough material-resource))
    (set (fn [ctx self old new]
           (project/resource-setter ctx self old new [:resource :material-resource]
             [:build-targets :material-build-targets])))
    (dynamic visible (g/constantly false)))
  (input body-resource resource/Resource)
  (input top-resource resource/Resource)
  (input material-resource resource/Resource)
  (input body-build-targets g/Any)
  (input top-build-targets g/Any)
  (input material-build-targets g/Any)
  (input body-scene g/Any)
  (input top-scene g/Any)
  (output save-value g/Any :cached save-value)
  (output scene g/Any :cached preview)
  (output build-targets g/Any :cached targets))
(defn- load-character [{:keys [resolve-resource-fn]} {:keys [node-id source-value owner-resource]}]
  (concat
    [(g/set-property node-id :animation (get source-value :animation ""))
     (g/set-property node-id :material (resolve-resource-fn owner-resource "/extensions/shared_character/resources/shared_skin.material"))]
    (for [key [:body :top]]
      (g/set-property node-id key (when (seq (key source-value)) (resolve-resource-fn owner-resource (key source-value)))))))
(fn [workspace]
  (g/transact
    (workspace/register-resource-type workspace
      :ext "sharedcharacter" :build-ext "sharedcharacterc" :label "Shared Character"
      :node-type SharedCharacterNode :textual? true :language "json"
      :read-fn read-config :write-fn write-config :load-fn load-character
      :dependencies-fn (fn [{:keys [resolve-proj-path-fn]} owner data]
                         (mapv #(resolve-proj-path-fn owner %) (filter seq [(:body data) (:top data)])))
      :icon "icons/32/Icons_22-Model.png" :category "Components" :view-types [:scene :text]
      :tags #{:component} :tag-opts {:component {:transform-properties #{:position :rotation :scale}}}
      :template "/extensions/shared_character/editor/resources/templates/template.sharedcharacter")))
