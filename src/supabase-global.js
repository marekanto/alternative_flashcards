import { createClient } from "@supabase/supabase-js";

// Preserve the global API used by the existing index.html without changing
// its authentication or synchronization implementation.
globalThis.supabase = { createClient };
