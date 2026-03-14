# MindFlow - Security and Privacy

Security is non-negotiable. MindFlow is built on the principle of least privilege and maximum privacy.

## Core Rules
- **Offline Only**: No cloud synchronization unless explicitly exported by the user.
- **Local AI**: No external API calls for AI inference. All processing happens in C++.
- **Immutable Originals**: The original text of a note is never deleted or overwritten by AI refinements.
- **Principle of Least Privilege**: The app requires minimal permissions.

## Security Controls
- **Input Sanitization**: All inputs (manual and AI-generated) are validated before being stored or rendered.
- **Data at Rest**: Sensitive data is stored in a local SQLite database, with potential for SQLCipher encryption in future phases.
- **Data in Transit**: Not applicable (no network traffic).
- **No Telemetry**: No tracking, analytics, or crash reporting to external servers without explicit opt-in.

## Audit Checklist
- [ ] Ensure AI prompt templates do not leak PII in logs.
- [ ] Verify that C++ memory management is leak-free to avoid crashes/security holes.
- [ ] Confirm that `original_text` is preserved during the refinement flow.
