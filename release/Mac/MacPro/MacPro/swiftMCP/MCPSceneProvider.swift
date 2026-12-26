import Foundation

/// The small bridge between the MCP transport and the editor's main-thread state.
/// The transport never touches AppKit objects directly.
final class MCPSceneProvider {
    let snapshot: () -> [[String: Any]]
    let renameMesh: (_ meshID: Int, _ name: String) -> Result<String, Error>
    let selectMesh: (_ meshID: Int) -> Result<String, Error>
    let models: () -> [[String: Any]]
    let currentModel: () -> [String: Any]
    let geometry: (_ meshID: Int, _ detail: String, _ maxVertices: Int) -> Result<String, Error>
    let preview: (_ meshID: Int?) -> Result<String, Error>
    let rotate: (_ dx: Float, _ dy: Float) -> Result<String, Error>
    let zoom: (_ amount: Float) -> Result<String, Error>
    let pan: (_ x: Float, _ y: Float) -> Result<String, Error>
    let resetView: () -> Result<String, Error>
    let isolate: (_ meshID: Int) -> Result<String, Error>
    let showAll: () -> Result<String, Error>
    let fillAnnotation: (_ meshID: Int, _ partID: String, _ name: String) -> Result<String, Error>
    let saveAnnotation: (_ meshID: Int) -> Result<String, Error>

    init(
        snapshot: @escaping () -> [[String: Any]],
        renameMesh: @escaping (_ meshID: Int, _ name: String) -> Result<String, Error>,
        selectMesh: @escaping (_ meshID: Int) -> Result<String, Error>,
        models: @escaping () -> [[String: Any]],
        currentModel: @escaping () -> [String: Any],
        geometry: @escaping (_ meshID: Int, _ detail: String, _ maxVertices: Int) -> Result<String, Error>,
        preview: @escaping (_ meshID: Int?) -> Result<String, Error>,
        rotate: @escaping (_ dx: Float, _ dy: Float) -> Result<String, Error>,
        zoom: @escaping (_ amount: Float) -> Result<String, Error>,
        pan: @escaping (_ x: Float, _ y: Float) -> Result<String, Error>,
        resetView: @escaping () -> Result<String, Error>,
        isolate: @escaping (_ meshID: Int) -> Result<String, Error>,
        showAll: @escaping () -> Result<String, Error>
        , fillAnnotation: @escaping (_ meshID: Int, _ partID: String, _ name: String) -> Result<String, Error>,
        saveAnnotation: @escaping (_ meshID: Int) -> Result<String, Error>
    ) {
        self.snapshot = snapshot
        self.renameMesh = renameMesh
        self.selectMesh = selectMesh
        self.models = models
        self.currentModel = currentModel
        self.geometry = geometry
        self.preview = preview
        self.rotate = rotate
        self.zoom = zoom
        self.pan = pan
        self.resetView = resetView
        self.isolate = isolate
        self.showAll = showAll
        self.fillAnnotation = fillAnnotation
        self.saveAnnotation = saveAnnotation
    }
}
