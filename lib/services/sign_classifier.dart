// Keep native TensorFlow Lite / dart:ffi out of browser builds.
export 'sign_classifier_web.dart'
    if (dart.library.io) 'sign_classifier_native.dart';
