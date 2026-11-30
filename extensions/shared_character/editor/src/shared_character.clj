(ns editor.shared-character
  (:require [clojure.data.json :as json]
            [clojure.string :as str]
            [dynamo.graph :as g]
            [editor.build-target :as bt]
            [editor.defold-project :as project]
            [editor.geom :as geom]
            [editor.graph-util :as gu]
            [editor.outline :as outline]
            [editor.resource :as resource]
            [editor.resource-node :as resource-node]
            [editor.scene :as scene]
            [editor.workspace :as workspace]))

(def ^:private icon "icons/32/Icons_22-Model.png")
(def ^:private compiler-class
  (delay (workspace/load-class! "com.dynamo.bob.pipeline.SharedCharacterBuilder")))
(defn- read-config [_ _ readable] (json/read-str (slurp readable) :key-fn keyword))
(defn- write-config [value] (str (json/write-str value) "\n"))

(g/defnode CharacterPartNode
  (property id g/Str (default "part"))
  (property model resource/Resource
    (value (gu/passthrough model-resource))
    (set (fn [ctx self old new]
           (project/resource-setter ctx self old new [:resource :model-resource]
             [:build-targets :model-build-targets] [:scene :model-scene])))
    (dynamic edit-type (g/constantly {:type resource/Resource :ext "model"})))
  (input model-resource resource/Resource)
  (input model-build-targets g/Any)
  (input model-scene g/Any)
  (output part-info g/Any :cached
    (g/fnk [_node-id id model model-build-targets]
      {:node-id _node-id :id id :model model :targets model-build-targets}))
  (output scene g/Any :cached
    (g/fnk [_node-id id model-scene]
      (when model-scene (scene/claim-scene model-scene _node-id id))))
  (output node-outline outline/OutlineData :cached
    (g/fnk [_node-id id model]
      {:node-id _node-id :node-outline-key id :label id :icon icon
       :link model :outline-show-link? true})))

(defn- attach-part [owner child]
  [(g/connect child :_node-id owner :nodes)
   (g/connect child :part-info owner :part-infos)
   (g/connect child :scene owner :part-scenes)
   (g/connect child :node-outline owner :child-outlines)])
(defn- add-part [owner id model]
  (g/make-nodes [child [CharacterPartNode :id id]]
    (g/set-property child :model model)
    (attach-part owner child)))
(defn- next-id [base existing]
  (first (remove existing (cons base (map #(str base "_" %) (range 2 Long/MAX_VALUE))))))
(defn- add-model [ctx owner _ model]
  (when model
    (let [base (str/replace (resource/base-name model) #"[^A-Za-z0-9_-]" "_")
          ids (set (map :id (g/node-value owner :part-infos ctx)))]
      (add-part owner (next-id (if (seq base) base "part") ids) model))))
(defn- outline-attach-part [owner child]
  (let [existing (set (map :id (g/node-value owner :part-infos)))
        id (next-id (g/node-value child :id) existing)]
    (concat [(g/set-property child :id id)] (attach-part owner child))))

(g/defnk save-value [source animation part-infos]
  {:source (or (resource/resource->proj-path source) "")
   :animation animation
   :parts (mapv (fn [{:keys [id model]}]
                  {:id id :model (or (resource/resource->proj-path model) "")}) part-infos)})
(g/defnk preview [_node-id part-scenes]
  (let [children (vec (keep identity part-scenes))]
    {:node-id _node-id
     :aabb (reduce geom/aabb-union geom/null-aabb (keep :aabb children))
     :children children}))
(defn- build-character [resource deps {:keys [source parts material animation]}]
  (let [path (fn [r] (if r (resource/proj-path (get deps r)) ""))]
    {:resource resource
     :content (clojure.lang.Reflector/invokeStaticMethod ^Class @compiler-class "compile"
                (to-array [(path source) (into-array String (map :id parts))
                           (into-array String (map #(path (:resource %)) parts))
                           animation (path material)]))}))
(g/defnk targets [_node-id resource source source-build-targets material-build-targets animation part-infos]
  (let [ids (map :id part-infos)
        error (cond
                (not source) "Choose a Source .model containing the skeleton and animations."
                (some #(not (re-matches #"[A-Za-z0-9_-]+" %)) ids) "Part IDs may contain only letters, digits, '_' or '-'."
                (not= (count ids) (count (set ids))) "Each part must have a unique ID."
                (some #(nil? (:model %)) part-infos) "Choose a .model for every part.")]
    (if error
      (g/error-fatal error)
      [(bt/with-content-hash
         {:node-id _node-id :resource (workspace/make-build-resource resource)
          :deps (distinct (concat source-build-targets (mapcat :targets part-infos) material-build-targets))
          :build-fn build-character
          :user-data {:source (:resource (first source-build-targets))
                      :parts (mapv (fn [{:keys [id targets]}] {:id id :resource (:resource (first targets))}) part-infos)
                      :material (:resource (first material-build-targets)) :animation animation}})])))
(g/defnode SharedCharacterNode
  (inherits resource-node/ResourceNode)
  (property source resource/Resource
    (value (gu/passthrough source-resource))
    (set (fn [ctx self old new]
           (project/resource-setter ctx self old new [:resource :source-resource]
             [:build-targets :source-build-targets])))
    (dynamic edit-type (g/constantly {:type resource/Resource :ext "model"})))
  (property animation g/Str (default ""))
  (property add-part resource/Resource
    (value (g/constantly nil))
    (set add-model)
    (dynamic edit-type (g/constantly {:type resource/Resource :ext "model"})))
  (property material resource/Resource
    (value (gu/passthrough material-resource))
    (set (fn [ctx self old new]
           (project/resource-setter ctx self old new [:resource :material-resource]
             [:build-targets :material-build-targets])))
    (dynamic visible (g/constantly false)))
  (display-order [:source :animation :add-part])
  (input source-resource resource/Resource)
  (input material-resource resource/Resource)
  (input source-build-targets g/Any)
  (input material-build-targets g/Any)
  (input part-infos g/Any :array)
  (input part-scenes g/Any :array)
  (output save-value g/Any :cached save-value)
  (output scene g/Any :cached preview)
  (output build-targets g/Any :cached targets)
  (output node-outline outline/OutlineData :cached
    (g/fnk [_node-id child-outlines]
      {:node-id _node-id :node-outline-key "Shared Character" :label "Shared Character" :icon icon
       :children child-outlines
       :child-reqs [{:node-type CharacterPartNode :tx-attach-fn outline-attach-part}]})))
(defn- load-character [{:keys [resolve-resource-fn]} {:keys [node-id source-value owner-resource]}]
  (concat
    [(g/set-property node-id :animation (get source-value :animation ""))
     (g/set-property node-id :source (when (seq (:source source-value)) (resolve-resource-fn owner-resource (:source source-value))))
     (g/set-property node-id :material (resolve-resource-fn owner-resource "/extensions/shared_character/resources/shared_skin.material"))]
    (mapcat (fn [{:keys [id model]}]
              (add-part node-id (or id "") (when (seq model) (resolve-resource-fn owner-resource model)))) (:parts source-value))))
(fn [workspace]
  (g/transact
    (workspace/register-resource-type workspace
      :ext "sharedcharacter" :build-ext "sharedcharacterc" :label "Shared Character"
      :node-type SharedCharacterNode :textual? true :language "json"
      :read-fn read-config :write-fn write-config :load-fn load-character
      :dependencies-fn (fn [{:keys [resolve-proj-path-fn]} owner data]
                         (mapv #(resolve-proj-path-fn owner %) (filter seq (cons (:source data) (map :model (:parts data))))))
      :icon icon :category "Components" :view-types [:scene :text]
      :tags #{:component} :tag-opts {:component {:transform-properties #{:position :rotation :scale}}}
      :template "/extensions/shared_character/editor/resources/templates/template.sharedcharacter")))
