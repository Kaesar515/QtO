const mindFlowAppVersion = String.fromEnvironment(
  'MINDFLOW_APP_VERSION',
  defaultValue: '1.0.0+1',
);

const mindFlowBuildStamp = String.fromEnvironment(
  'MINDFLOW_BUILD_STAMP',
  defaultValue: 'local-dev',
);

const mindFlowGemma31bDownloadUrl = String.fromEnvironment(
  'MINDFLOW_GEMMA31B_DOWNLOAD_URL',
  defaultValue:
      'https://github.com/Kaesar515/MindFlow/releases/latest/download/gemma3-1b-it-int4.litertlm',
);
