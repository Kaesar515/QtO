const mindFlowAppVersion = String.fromEnvironment(
  'MINDFLOW_APP_VERSION',
  defaultValue: '1.0.2+5',
);

const mindFlowBuildStamp = String.fromEnvironment(
  'MINDFLOW_BUILD_STAMP',
  defaultValue: 'local-dev',
);

const mindFlowGemma31bDownloadUrl = String.fromEnvironment(
  'MINDFLOW_GEMMA31B_DOWNLOAD_URL',
  defaultValue:
      'https://media.githubusercontent.com/media/Kaesar515/QtO_models/d96c2084312ee8575d8b70a08aac95fdafa5d05f/models/gemma3-1b-it-int4.litertlm',
);

const mindFlowGemma31bModelInfoUrl =
    'https://huggingface.co/litert-community/Gemma3-1B-IT';
