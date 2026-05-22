import 'package:mind_flow/ai/model_install_state.dart';
import 'package:mind_flow/database/app_database.dart';

const qtoProModelId = 'gemma-4-e2b-it-litert-lm';
const qtoBaseModelId = 'gemma-3-1b-it-litert-lm';

bool releaseModelInstallPromptRequired(Iterable<AiManagedModel> models) {
  return !models.any((model) => AiModelInstallState.isReady(model.installState));
}

AiManagedModel? qtoProModel(Iterable<AiManagedModel> models) {
  for (final model in models) {
    if (model.modelId == qtoProModelId) {
      return model;
    }
  }
  return null;
}

AiManagedModel? qtoBaseModel(Iterable<AiManagedModel> models) {
  for (final model in models) {
    if (model.modelId == qtoBaseModelId) {
      return model;
    }
  }
  return null;
}

String formatManagedModelSizeGb(int bytes) {
  return '${(bytes / 1000 / 1000 / 1000).toStringAsFixed(2)} GB';
}
