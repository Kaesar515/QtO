const mindFlowAppVersion = String.fromEnvironment(
  'MINDFLOW_APP_VERSION',
  defaultValue: '1.0.0+1',
);

const mindFlowBuildStamp = String.fromEnvironment(
  'MINDFLOW_BUILD_STAMP',
  defaultValue: 'local-dev',
);
