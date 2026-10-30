# Supabase Client Integration

This folder contains the Flutter-side Supabase client SDK integration for Coal Trading ERP.

```text
lib/core/supabase_client/
├── client/      # Environment and client configuration (SupabaseEnvironment)
├── services/    # Supabase initialization and integration services
├── providers/   # Riverpod services and client providers
├── auth/        # Auth/session adapters
├── database/    # Typed database and RPC adapters
└── sync/        # Push/pull synchronization adapters
```

Keep service-role keys and other secrets out of the application. Financial writes must pass through validated server-side commands.
