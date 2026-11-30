// Flow: Conditional export selecting mobile purchases_flutter bridge on IO or Web stub.
// Public: PurchasesFlutterBridge
// Depends: purchases_flutter_bridge_stub.dart / purchases_flutter_bridge_mobile.dart
// CalledBy: flutter_monetization_kit_revenuecat.dart

export 'purchases_flutter_bridge_stub.dart'
    if (dart.library.io) 'purchases_flutter_bridge_mobile.dart'
    show PurchasesFlutterBridge;
