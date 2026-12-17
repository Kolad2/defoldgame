(ns editor.go-reference
  (:require [clojure.data.json :as json]
            [clojure.set :as set]
            [clojure.string :as str]
            [dynamo.graph :as g]
            [editor.build-target :as bt]
            [editor.defold-project :as project]
            [editor.fxui :as fxui]
            [editor.geom :as geom]
            [editor.graph-util :as gu]
            [editor.properties :as properties]
            [editor.properties-view :as properties-view]
            [editor.resource :as resource]
            [editor.resource-node :as resource-node]
            [editor.workspace :as workspace])
  (:import [javafx.beans.value ChangeListener]
           [javafx.event EventHandler]
           [javafx.scene.control ButtonType Dialog TextField TreeItem TreeView]
           [javafx.scene.input MouseButton]
           [javafx.scene.layout VBox Priority]
           [javafx.util Callback]))

;; Use the editor's namespace index for actual instance IDs. The Outline supplies
;; display names and parenting, neither of which determines the runtime address.
(defrecord Choice [id text]
  Object (toString [_] text))

(defn- choices [outline go-ids]
  (let [by-node (set/map-invert go-ids)]
    (letfn [(entry [{:keys [node-id node-outline-key label children]}]
              (let [id (get by-node node-id)
                    items (into [] (keep entry) children)
                    title (if (string? label) label node-outline-key)]
                (when (or id (seq items))
                  {:choice (->Choice (when id (str "/" id))
                                      (if id (str title "    /" id) (str title "  (collection)")))
                   :children items})))]
      (into [] (keep entry) (:children outline)))))

(defn- make-root [entries query selected]
  (let [root (TreeItem.)
        match (volatile! nil)]
    (letfn [(append! [^TreeItem parent {:keys [choice children]}]
              (let [item (TreeItem. choice)]
                (doseq [child children] (append! item child))
                (when (or (not (.isLeaf item))
                          (and (:id choice) (str/includes? (str/lower-case (:text choice)) query)))
                  (.setExpanded item true)
                  (.add (.getChildren parent) item)
                  (when (= selected (:id choice)) (vreset! match item)))))]
      (doseq [entry entries] (append! root entry))
      [root @match])))

(defn- picker [owner path entries selected]
  (let [dialog (Dialog.)
        pane (.getDialogPane dialog)
        search (doto (TextField.) (.setPromptText "Filter by name or instance ID"))
        tree (doto (TreeView.) (.setShowRoot false))
        selection (.getSelectionModel tree)
        content (VBox. 8.0)
        current-id (fn [] (some-> selection .getSelectedItem .getValue :id))
        refresh! (fn [query]
                   (let [[root match] (make-root entries (str/lower-case (str/trim query))
                                                  (or (current-id) selected))]
                     (.clearSelection selection)
                     (.setRoot tree root)
                     (when match
                       (let [row (.getRow tree match)]
                         (.select selection (int row))
                         (.scrollTo tree row)))))]
    (when owner (.initOwner dialog owner))
    (.setTitle dialog "Select Game Object")
    (.setHeaderText dialog path)
    (.setResizable dialog true)
    (.setPrefSize content 560.0 440.0)
    (VBox/setVgrow tree Priority/ALWAYS)
    (.addAll (.getChildren content) [search tree])
    (.setContent pane content)
    (.addAll (.getButtonTypes pane) [ButtonType/OK ButtonType/CANCEL])
    (let [ok (.lookupButton pane ButtonType/OK)]
      (.setDisable ok true)
      (.addListener (.selectedItemProperty selection)
        (reify ChangeListener (changed [_ _ _ _] (.setDisable ok (nil? (current-id))))))
      (.setOnMouseClicked tree
        (reify EventHandler
          (handle [_ event]
            (when (and (= MouseButton/PRIMARY (.getButton event)) (= 2 (.getClickCount event))
                       (current-id))
              (.fire ok))))))
    (.addListener (.textProperty search)
      (reify ChangeListener (changed [_ _ _ query] (refresh! query))))
    (.setResultConverter dialog
      (reify Callback (call [_ button] (when (= button ButtonType/OK) (current-id)))))
    (refresh! "")
    dialog))

(defn- pick! [project node owner]
  (let [source (g/node-value node :collection)
        coll (project/get-resource-node project source)
        items (choices (g/node-value coll :node-outline) (g/node-value coll :go-inst-ids))
        previous (g/node-value node :object-id)
        dialog (picker owner (resource/proj-path source) items previous)]
    (when-let [id (.orElse (.showAndWait dialog) nil)]
      (when (not= previous id)
        (g/transact (concat (g/operation-label "Select referenced game object")
                            [(g/set-property node :object-id id)]))))))

(defmethod properties-view/make-control-view ::object-picker [property {:keys [project]} localization-state]
  (let [node (first (:node-ids property))
        id (first (:values property))
        single? (= 1 (count (:node-ids property)))
        message (:message (properties/validation-message property))]
    (cond-> {:fx/type fxui/button
             :text (cond (not single?) "Select one reference"
                         (str/blank? id) "Select Game Object..."
                         message (str "Missing: " id)
                         :else (str id "  ..."))
             :max-width Double/MAX_VALUE
             :disable (or (not single?) (properties/read-only? property)
                          (not (:available (:edit-type property))))
             :on-action (fn [event] (pick! project node (-> event .getSource .getScene .getWindow)))}
      message (fxui/apply-tooltip {:severity :error :message (localization-state message)})
      (and single? (not message)) (fxui/apply-tooltip {:severity :info :message id}))))

(defn- read-reference [_ _ readable]
  (let [{:keys [collection object_id]} (json/read-str (slurp readable :encoding "UTF-8") :key-fn keyword)]
    (when-not (and (string? collection) (string? object_id))
      (throw (ex-info "GOReference requires collection and object_id strings." {})))
    {:collection collection :object_id object_id}))

(defn- build-reference [resource _ {:keys [collection object_id]}]
  {:resource resource
   :content (clojure.lang.Reflector/invokeStaticMethod
              ^Class (workspace/load-class! "com.dynamo.bob.pipeline.GOReferenceBuilder")
              "compileReference" (object-array [collection object_id]))})

(defn- invalid-reference [collection object-id instance-ids]
  (cond
    (not (and collection (= "collection" (resource/type-ext collection)) (resource/exists? collection)))
    "Select an existing .collection file."
    (empty? instance-ids) "This collection has no game objects."
    (str/blank? object-id) "Select a game object."
    (not (and (str/starts-with? object-id "/") (contains? instance-ids (subs object-id 1))))
    (str "Game object " object-id " does not exist in " (resource/proj-path collection) ".")))

(g/defnode GOReferenceNode
  (inherits resource-node/ResourceNode)
  (input source-resource resource/Resource)
  (input instance-ids g/Any)
  (property collection resource/Resource
    (value (gu/passthrough source-resource))
    (set (fn [ctx self old new]
           (concat (project/resource-setter ctx self old new
                     [:resource :source-resource] [:go-inst-ids :instance-ids])
                   (when (and old (not= old new))
                     [(g/set-property self :object-id "")]))))
    (dynamic read-only? (g/fnk [_node-id] (g/override? (g/now) _node-id)))
    (dynamic edit-type (g/constantly {:type resource/Resource :ext "collection"})))
  (property object-id g/Str (default "")
    (dynamic label (g/constantly "Game Object"))
    (dynamic read-only? (g/fnk [_node-id] (g/override? (g/now) _node-id)))
    (dynamic edit-type (g/fnk [instance-ids] {:type ::object-picker :available (boolean (seq instance-ids))}))
    (dynamic error (g/fnk [collection object-id instance-ids]
                     (when-let [message (invalid-reference collection object-id instance-ids)]
                       (g/error-fatal message)))))
  (display-order [:collection :object-id])
  (output scene g/Any (g/fnk [_node-id] {:node-id _node-id :aabb geom/empty-bounding-box :children []}))
  (output save-value g/Any :cached
    (g/fnk [collection object-id]
      {:collection (or (resource/resource->proj-path collection) "") :object_id object-id}))
  (output build-targets g/Any :cached
    (g/fnk [_node-id resource collection object-id instance-ids save-value]
      (if-let [message (invalid-reference collection object-id instance-ids)]
        (g/error-fatal message {:node-id _node-id :label :object-id})
        [(bt/with-content-hash
           {:node-id _node-id :resource (workspace/make-build-resource resource)
            :build-fn build-reference :user-data save-value})]))))

(defn- load-reference [{:keys [resolve-resource-fn]} {:keys [node-id owner-resource source-value]}]
  [(g/set-property node-id :collection (resolve-resource-fn owner-resource (:collection source-value)))
   (g/set-property node-id :object-id (:object_id source-value))])

(fn [workspace]
  (g/transact
    (workspace/register-resource-type workspace
      :ext "goreference" :build-ext "goreference.scriptc" :label "GOReference" :node-type GOReferenceNode
      :textual? true :language "json" :read-fn read-reference :load-fn load-reference
      :write-fn (fn [value] (json/write-str value :escape-unicode false :escape-slash false))
      :icon "icons/32/Icons_11-Script-general.png" :category "Components"
      :view-types [:scene :text] :tags #{:component :overridable-properties}
      :tag-opts {:component {:transform-properties #{}}}
      :template "/extensions/go_reference/editor/resources/templates/template.goreference")))
