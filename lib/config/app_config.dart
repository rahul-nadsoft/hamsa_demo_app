import 'package:hamsa_voice_flutter/hamsa_voice_flutter.dart';

/// ─────────────────────────────────────────────
///  Change this ONE line to switch environment
/// ─────────────────────────────────────────────
const _env = AppEnv.dev;
// const _env = AppEnv.production;
// const _env = AppEnv.staging;

enum AppEnv { dev, staging, production, productionUae }

final appConfig = switch (_env) {
  AppEnv.dev          => CallsConfig.dev,
  AppEnv.staging      => CallsConfig.staging,
  AppEnv.production   => CallsConfig.production,
  AppEnv.productionUae => CallsConfig.productionUae,
};
