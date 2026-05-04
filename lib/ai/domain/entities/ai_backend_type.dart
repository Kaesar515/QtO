enum AiBackendType {
  llamaCpu('llama_cpu', 'CPU (llama.cpp)'),
  llamaVulkan('llama_vulkan', 'GPU (Vulkan)'),
  androidLiteRtLm('android_litert_lm', 'LiteRT-LM (Android C++)'),
  androidQnnNpu('android_qnn_npu', 'NPU (QNN)'),
  iosCoreMlCpuOnly('ios_coreml_cpu_only', 'Core ML CPU'),
  iosCoreMlCpuGpu('ios_coreml_cpu_gpu', 'Core ML CPU + GPU'),
  iosCoreMlCpuNe('ios_coreml_cpu_ne', 'Core ML CPU + Neural Engine'),
  iosCoreMlAll('ios_coreml_all', 'Core ML All Units');

  const AiBackendType(this.value, this.label);

  final String value;
  final String label;

  bool get isCpuFallback => this == AiBackendType.llamaCpu;

  static AiBackendType? tryFromValue(String? value) {
    for (final item in AiBackendType.values) {
      if (item.value == value) {
        return item;
      }
    }
    return null;
  }

  static AiBackendType fromValue(String? value) {
    return tryFromValue(value) ?? AiBackendType.llamaCpu;
  }
}
