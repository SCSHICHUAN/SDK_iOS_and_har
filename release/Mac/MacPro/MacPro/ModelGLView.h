#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/// Desktop OpenGL 4.1 view: load a model and orbit/zoom browse.
@interface ModelGLView : NSOpenGLView
- (BOOL)loadModelAtPath:(NSString *)path;
- (void)dolly:(float)amount;
- (void)cameraPan:(float)amount;
- (void)cameraPanY:(float)amount;
- (void)orbit:(float)dx dy:(float)dy;
- (void)orbitEnd;
- (void)resetView;
- (void)lightDolly:(float)amount;
- (void)lightMoveX:(float)amount;
- (void)explode:(float)factor;
- (void)setExplodeFactor:(float)factor;
- (void)implode;
/// 屏幕点选取（左上原点，与 UIKit 一致）；返回 mesh 下标，未中 -1。
- (NSInteger)pickAtX:(CGFloat)x y:(CGFloat)y;
- (void)clearSelection;
- (void)selectMesh:(NSInteger)meshId;
- (NSInteger)meshCount;
- (NSArray<NSString *> *)meshNames;
- (nullable NSString *)meshGeometryJSON:(NSInteger)meshId detail:(NSString *)detail maxVertices:(NSInteger)maxVertices;
- (nullable NSString *)previewPNGBase64;
@property (nonatomic, copy, nullable) void (^onPick)(NSInteger meshId);
- (void)setDirLightEnabled:(BOOL)enabled;
- (void)setDirLightIntensity:(float)intensity;
- (void)setSpotLightEnabled:(BOOL)enabled;
- (void)setSpotLightIntensity:(float)intensity;
- (void)setPointLightEnabled:(BOOL)enabled;
- (void)setPointLightIntensity:(float)intensity;
- (void)setPointLightColorR:(float)r g:(float)g b:(float)b;
@property (nonatomic, assign) BOOL dragControlsLight;
@property (nonatomic, assign) BOOL faceCameraEnabled;
@property (nonatomic, assign) BOOL partIsolateEnabled;
@property (nonatomic, assign) BOOL meshOnlyEnabled;

- (NSInteger)animationCount;
- (NSArray<NSString *> *)animationNames;
- (BOOL)playAnimationAtIndex:(NSInteger)index;

- (void)pauseRendering;
- (void)resumeRendering;
- (void)shutdown;
@end

NS_ASSUME_NONNULL_END
