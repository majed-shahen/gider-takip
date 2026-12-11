import 'package:camera/camera.dart';

/// Why the camera preview can't be shown.
enum CameraProblem {
  /// The user said no to the camera permission (or it's turned off in
  /// Settings).
  permissionDenied,

  /// The phone (or emulator) has no camera.
  noCamera,

  /// Anything else (camera in use by another app...).
  other,
}

/// The camera plugin reports a refused permission with codes starting with
/// "CameraAccess" (Android: CameraAccessDenied; iOS also
/// CameraAccessDeniedWithoutPrompt, CameraAccessRestricted).
CameraProblem cameraProblemFor(CameraException error) =>
    error.code.startsWith('CameraAccess')
    ? CameraProblem.permissionDenied
    : CameraProblem.other;

/// Turkish text shown in the preview area.
String cameraProblemMessage(CameraProblem problem) => switch (problem) {
  CameraProblem.permissionDenied =>
    "Kamera izni yok. Ayarlar > Uygulamalar > Payım > İzinler'den aç.",
  CameraProblem.noCamera =>
    'Kamera bulunamadı. Galeriden fotoğraf seçebilirsin.',
  CameraProblem.other => 'Kamera açılamadı. Galeriden fotoğraf seçebilirsin.',
};
