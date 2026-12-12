{{flutter_js}}
{{flutter_build_config}}

const appBuildVersion = String({{flutter_service_worker_version}});
for (const build of _flutter.buildConfig.builds) {
  if (build.mainJsPath) {
    build.mainJsPath += `?v=${encodeURIComponent(appBuildVersion)}`;
  }
}

_flutter.loader.load();
