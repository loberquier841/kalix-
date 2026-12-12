import 'dart:io' as io;

const bool isWeb = false;
bool get isMacOS => io.Platform.isMacOS;
bool get isWindows => io.Platform.isWindows;
bool get isLinux => io.Platform.isLinux;
bool get isAndroid => io.Platform.isAndroid;
bool get isIOS => io.Platform.isIOS;
String get name => io.Platform.operatingSystem;
