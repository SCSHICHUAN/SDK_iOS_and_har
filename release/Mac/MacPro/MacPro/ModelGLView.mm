#import "ModelGLView.h"

#include "core/gl_viewer.h"

#define GL_SILENCE_DEPRECATION 1
#import <OpenGL/gl3.h>
#import <OpenGL/OpenGL.h>
#import <QuartzCore/QuartzCore.h>

@implementation ModelGLView {
  CADisplayLink *_displayLink;
  CoreGlViewer *_viewer;
  BOOL _shutDown;
  BOOL _ready;
  NSPoint _lastDrag;
  BOOL _dragged;
  NSString *_currentModelPath;
}

@synthesize dragControlsLight = _dragControlsLight;
@synthesize faceCameraEnabled = _faceCameraEnabled;
@synthesize partIsolateEnabled = _partIsolateEnabled;
@synthesize meshOnlyEnabled = _meshOnlyEnabled;

+ (NSOpenGLPixelFormat *)browsePixelFormat {
  NSOpenGLPixelFormatAttribute attrs[] = {
      NSOpenGLPFAOpenGLProfile, NSOpenGLProfileVersion4_1Core,
      NSOpenGLPFAColorSize,     24,
      NSOpenGLPFAAlphaSize,     8,
      NSOpenGLPFADepthSize,     24,
      NSOpenGLPFADoubleBuffer,
      NSOpenGLPFAAccelerated,
      NSOpenGLPFAAllowOfflineRenderers,
      0};
  return [[NSOpenGLPixelFormat alloc] initWithAttributes:attrs];
}

- (instancetype)initWithFrame:(NSRect)frame {
  self = [super initWithFrame:frame pixelFormat:[ModelGLView browsePixelFormat]];
  if (self) {
    [self commonInit];
  }
  return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
  self = [super initWithCoder:coder];
  if (self) {
    self.pixelFormat = [ModelGLView browsePixelFormat];
    [self commonInit];
  }
  return self;
}

- (void)commonInit {
  _dragControlsLight = NO;
  _faceCameraEnabled = YES;
  _partIsolateEnabled = YES;
  _meshOnlyEnabled = NO;
  _shutDown = NO;
  _ready = NO;
  _dragged = NO;
  self.wantsBestResolutionOpenGLSurface = YES;
  [self prepareViewer];
}

- (BOOL)isFlipped {
  return YES;
}

- (BOOL)acceptsFirstResponder {
  return YES;
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
  (void)event;
  return YES;
}

- (void)prepareOpenGL {
  [super prepareOpenGL];
  [self prepareViewer];
}

- (void)prepareViewer {
  if (_ready || _shutDown) return;
  NSOpenGLContext *ctx = self.openGLContext;
  if (!ctx) return;
  [ctx makeCurrentContext];
  GLint swap = 1;
  [ctx setValues:&swap forParameter:NSOpenGLContextParameterSwapInterval];
  glEnable(GL_DEPTH_TEST);
  _viewer = core_gl_viewer_create();
  _ready = (_viewer != nullptr);
  if (_viewer) {
    core_gl_viewer_set_face_camera(_viewer, _faceCameraEnabled ? 1 : 0);
    core_gl_viewer_set_part_isolate(_viewer, _partIsolateEnabled ? 1 : 0);
    core_gl_viewer_set_mesh_only(_viewer, _meshOnlyEnabled ? 1 : 0);
  }
  [self resizeStorage];
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (_shutDown) return;
  if (self.window) {
    [self resumeRendering];
  } else {
    [self pauseRendering];
  }
}

- (void)reshape {
  [super reshape];
  if (!_shutDown) [self resizeStorage];
}

- (CGFloat)backingScale {
  if (self.window) return self.window.backingScaleFactor;
  return NSScreen.mainScreen.backingScaleFactor ?: 1.0;
}

- (void)resizeStorage {
  if (_shutDown) return;
  NSOpenGLContext *ctx = self.openGLContext;
  if (!ctx) return;
  [ctx makeCurrentContext];
  [ctx update];
  const NSRect backing = [self convertRectToBacking:self.bounds];
  const int w = (int)MAX(backing.size.width, 1.0);
  const int h = (int)MAX(backing.size.height, 1.0);
  if (_viewer) core_gl_viewer_resize(_viewer, w, h);
}

- (BOOL)loadModelAtPath:(NSString *)path {
  if (_shutDown) return NO;
  [self prepareViewer];
  if (!_viewer) return NO;
  [self.openGLContext makeCurrentContext];
  int rc = core_gl_viewer_load(_viewer, path.fileSystemRepresentation);
  if (rc == 0) _currentModelPath = [path copy];
  return rc == 0;
}

- (NSInteger)animationCount {
  if (!_viewer) return 0;
  return (NSInteger)core_gl_viewer_animation_count(_viewer);
}

- (NSArray<NSString *> *)animationNames {
  NSMutableArray<NSString *> *names = [NSMutableArray array];
  if (!_viewer) return names;
  const int n = core_gl_viewer_animation_count(_viewer);
  for (int i = 0; i < n; ++i) {
    const char *raw = core_gl_viewer_animation_name(_viewer, i);
    NSString *label = raw ? [NSString stringWithUTF8String:raw]
                          : [NSString stringWithFormat:@"Anim %d", i];
    NSRange pipe = [label rangeOfString:@"|" options:NSBackwardsSearch];
    if (pipe.location != NSNotFound) {
      label = [label substringFromIndex:pipe.location + 1];
    }
    [names addObject:label];
  }
  return names;
}

- (BOOL)playAnimationAtIndex:(NSInteger)index {
  if (!_viewer) return NO;
  return core_gl_viewer_play_animation(_viewer, (int)index, 1) == 0;
}

- (void)dolly:(float)amount {
  if (_viewer) core_gl_viewer_dolly(_viewer, amount);
}

- (void)cameraPan:(float)amount {
  if (_viewer) core_gl_viewer_camera_pan(_viewer, amount);
}

- (void)cameraPanY:(float)amount {
  if (_viewer) core_gl_viewer_camera_pan_y(_viewer, amount);
}

- (void)orbit:(float)dx dy:(float)dy {
  if (_viewer) core_gl_viewer_orbit(_viewer, dx, dy);
}

- (void)orbitEnd {
  if (_viewer) core_gl_viewer_orbit_end(_viewer);
}

- (void)resetView {
  if (_viewer) {
    core_gl_viewer_load(_viewer, _currentModelPath.UTF8String);
  }
}

- (void)lightDolly:(float)amount {
  if (_viewer) core_gl_viewer_light_move_z(_viewer, amount);
}

- (void)lightMoveX:(float)amount {
  if (_viewer) core_gl_viewer_light_move_x(_viewer, amount);
}

- (void)explode:(float)factor {
  if (_viewer) core_gl_viewer_explode(_viewer, factor);
}

- (void)setExplodeFactor:(float)factor {
  if (_viewer) core_gl_viewer_set_explode_factor(_viewer, factor);
}

- (void)implode {
  if (_viewer) core_gl_viewer_implode(_viewer);
}

- (NSInteger)pickAtX:(CGFloat)x y:(CGFloat)y {
  if (!_viewer) return -1;
  const CGFloat scale = [self backingScale];
  return (NSInteger)core_gl_viewer_pick(_viewer, (float)(x * scale), (float)(y * scale));
}

- (void)clearSelection {
  if (_viewer) core_gl_viewer_clear_selection(_viewer);
}

- (void)selectMesh:(NSInteger)meshId {
  if (_viewer) core_gl_viewer_select(_viewer, (int)meshId);
}

- (void)setFaceCameraEnabled:(BOOL)faceCameraEnabled {
  _faceCameraEnabled = faceCameraEnabled;
  if (_viewer) core_gl_viewer_set_face_camera(_viewer, faceCameraEnabled ? 1 : 0);
}

- (void)setPartIsolateEnabled:(BOOL)partIsolateEnabled {
  _partIsolateEnabled = partIsolateEnabled;
  if (_viewer) core_gl_viewer_set_part_isolate(_viewer, partIsolateEnabled ? 1 : 0);
}

- (void)setMeshOnlyEnabled:(BOOL)meshOnlyEnabled {
  _meshOnlyEnabled = meshOnlyEnabled;
  if (_viewer) core_gl_viewer_set_mesh_only(_viewer, meshOnlyEnabled ? 1 : 0);
}

- (NSInteger)meshCount {
  if (!_viewer) return 0;
  return (NSInteger)core_gl_viewer_mesh_count(_viewer);
}

- (NSArray<NSString *> *)meshNames {
  NSMutableArray<NSString *> *names = [NSMutableArray array];
  if (!_viewer) return names;
  const int n = core_gl_viewer_mesh_count(_viewer);
  for (int i = 0; i < n; ++i) {
    const char *raw = core_gl_viewer_mesh_name(_viewer, i);
    [names addObject:raw ? [NSString stringWithUTF8String:raw] : @""];
  }
  return names;
}

- (NSString *)meshGeometryJSON:(NSInteger)meshId detail:(NSString *)detail maxVertices:(NSInteger)maxVertices {
  if (!_viewer) return nil;
  const char *raw = core_gl_viewer_mesh_geometry_json(_viewer, (int)meshId,
                                                      detail.UTF8String, (int)maxVertices);
  return raw ? [NSString stringWithUTF8String:raw] : nil;
}

- (NSString *)previewPNGBase64 {
  if (!_viewer || _shutDown || !self.openGLContext) return nil;

  NSOpenGLContext *ctx = self.openGLContext;
  [ctx makeCurrentContext];
  CGLLockContext(ctx.CGLContextObj);

  [self resizeStorage];
  const NSRect backing = [self convertRectToBacking:self.bounds];
  const NSInteger width = MAX((NSInteger)backing.size.width, 1);
  const NSInteger height = MAX((NSInteger)backing.size.height, 1);
  const NSInteger bytesPerRow = width * 4;
  NSMutableData *pixels = [NSMutableData dataWithLength:bytesPerRow * height];

  // Render and read before flushBuffer swaps the double buffer. The previous
  // cacheDisplayInRect path does not capture an NSOpenGLView framebuffer and
  // therefore produced an all-black PNG.
  core_gl_viewer_render(_viewer);
  glPixelStorei(GL_PACK_ALIGNMENT, 1);
  glReadPixels(0, 0, (GLsizei)width, (GLsizei)height, GL_RGBA, GL_UNSIGNED_BYTE,
               pixels.mutableBytes);
  glFinish();

  // OpenGL's origin is at the bottom-left; PNG viewers expect top-left.
  uint8_t *bytes = (uint8_t *)pixels.mutableBytes;
  NSMutableData *row = [NSMutableData dataWithLength:bytesPerRow];
  for (NSInteger y = 0; y < height / 2; ++y) {
    uint8_t *top = bytes + y * bytesPerRow;
    uint8_t *bottom = bytes + (height - 1 - y) * bytesPerRow;
    memcpy(row.mutableBytes, top, bytesPerRow);
    memcpy(top, bottom, bytesPerRow);
    memcpy(bottom, row.bytes, bytesPerRow);
  }

  unsigned char *planes[5] = { bytes, NULL, NULL, NULL, NULL };
  NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
      initWithBitmapDataPlanes:planes
                    pixelsWide:width
                    pixelsHigh:height
                 bitsPerSample:8
               samplesPerPixel:4
                      hasAlpha:YES
                      isPlanar:NO
                colorSpaceName:NSDeviceRGBColorSpace
                   bitmapFormat:NSBitmapFormatAlphaNonpremultiplied
                    bytesPerRow:bytesPerRow
                   bitsPerPixel:32];
  NSData *data = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
  [ctx flushBuffer];
  CGLUnlockContext(ctx.CGLContextObj);
  return data ? [data base64EncodedStringWithOptions:0] : nil;
}

- (void)setDirLightEnabled:(BOOL)enabled {
  if (_viewer) core_gl_viewer_set_dir_light(_viewer, enabled ? 1 : 0);
}

- (void)setDirLightIntensity:(float)intensity {
  if (_viewer) core_gl_viewer_set_dir_light_intensity(_viewer, intensity);
}

- (void)setSpotLightEnabled:(BOOL)enabled {
  if (_viewer) core_gl_viewer_set_spot_light(_viewer, enabled ? 1 : 0);
}

- (void)setSpotLightIntensity:(float)intensity {
  if (_viewer) core_gl_viewer_set_spot_light_intensity(_viewer, intensity);
}

- (void)setPointLightEnabled:(BOOL)enabled {
  if (_viewer) core_gl_viewer_set_point_light(_viewer, enabled ? 1 : 0);
}

- (void)setPointLightIntensity:(float)intensity {
  if (_viewer) core_gl_viewer_set_point_light_intensity(_viewer, intensity);
}

- (void)setPointLightColorR:(float)r g:(float)g b:(float)b {
  if (_viewer) core_gl_viewer_set_point_light_color(_viewer, r, g, b);
}

- (NSPoint)flippedPoint:(NSEvent *)event {
  return [self convertPoint:event.locationInWindow fromView:nil];
}

- (void)mouseDown:(NSEvent *)event {
  _lastDrag = [self flippedPoint:event];
  _dragged = NO;
}

- (void)mouseDragged:(NSEvent *)event {
  if (!_viewer) return;
  const NSPoint p = [self flippedPoint:event];
  const float dx = (float)(p.x - _lastDrag.x);
  const float dy = (float)(p.y - _lastDrag.y);
  _lastDrag = p;
  if (fabsf(dx) + fabsf(dy) > 0.4f) _dragged = YES;
  if (_dragControlsLight) {
    const float scale = (float)[self backingScale];
    core_gl_viewer_light_drag(_viewer, dx * scale, -dy * scale);
  } else {
    core_gl_viewer_orbit(_viewer, dx, dy);
  }
}

- (void)mouseUp:(NSEvent *)event {
  if (!_viewer) return;
  if (!_dragControlsLight) core_gl_viewer_orbit_end(_viewer);
  if (_dragged) {
    return;
  }
  if (_dragControlsLight) return;
  const NSPoint p = [self flippedPoint:event];
  const NSInteger hit = [self pickAtX:p.x y:p.y];
  if (hit < 0) [self clearSelection];
  if (self.onPick) self.onPick(hit);
}

- (void)scrollWheel:(NSEvent *)event {
  if (!_viewer) return;
  CGFloat dy = event.scrollingDeltaY;
  if (event.hasPreciseScrollingDeltas) dy *= 0.02;
  else dy *= 0.08;
  const float scale = (float)MAX(0.2, 1.0 + dy);
  core_gl_viewer_zoom(_viewer, scale);
}

- (void)magnifyWithEvent:(NSEvent *)event {
  if (!_viewer) return;
  const float scale = (float)MAX(0.2, 1.0 + event.magnification);
  core_gl_viewer_zoom(_viewer, scale);
}

- (void)drawRect:(NSRect)dirtyRect {
  (void)dirtyRect;
  [self renderFrame];
}

- (void)onTick:(CADisplayLink *)link {
  (void)link;
  [self renderFrame];
}

- (void)renderFrame {
  if (!_viewer || _shutDown || !self.window) return;
  NSOpenGLContext *ctx = self.openGLContext;
  if (!ctx) return;
  [ctx makeCurrentContext];
  CGLLockContext(ctx.CGLContextObj);
  [self resizeStorage];
  core_gl_viewer_render(_viewer);
  [ctx flushBuffer];
  CGLUnlockContext(ctx.CGLContextObj);
}

- (void)pauseRendering {
  [_displayLink invalidate];
  _displayLink = nil;
}

- (void)resumeRendering {
  if (_shutDown) return;
  [self prepareViewer];
  if (_displayLink) {
    _displayLink.paused = NO;
    return;
  }
  _displayLink = [self displayLinkWithTarget:self selector:@selector(onTick:)];
  [_displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)shutdown {
  if (_shutDown) return;
  _shutDown = YES;
  [self pauseRendering];
  NSOpenGLContext *ctx = self.openGLContext;
  if (ctx) {
    [ctx makeCurrentContext];
    if (_viewer) {
      core_gl_viewer_destroy(_viewer);
      _viewer = nullptr;
    }
    [NSOpenGLContext clearCurrentContext];
  }
}

- (void)dealloc {
  [self shutdown];
}

@end
