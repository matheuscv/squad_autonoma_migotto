-- ============================================================
-- ROLLBACK COMPLETO — Squad Autônomo
-- Cole no SQL Editor do Supabase e execute.
-- Remove TUDO criado pelo schema.sql + todas as migrations (v3-v15).
-- Após executar, rode o schema.sql + setup-all.sql novamente do zero.
-- ============================================================

-- ============================================================
-- 1. REMOVER TRIGGERS
-- ============================================================
DROP TRIGGER IF EXISTS on_auth_user_created  ON auth.users;
DROP TRIGGER IF EXISTS trg_features_touch    ON features;
DROP TRIGGER IF EXISTS trg_cards_touch       ON cards;
DROP TRIGGER IF EXISTS trg_chunks_touch      ON chunks;

-- ============================================================
-- 2. REMOVER FUNCTIONS
-- ============================================================
DROP FUNCTION IF EXISTS public.handle_new_user()        CASCADE;
DROP FUNCTION IF EXISTS public.touch_updated_at()       CASCADE;
DROP FUNCTION IF EXISTS public._add_to_realtime(text)   CASCADE;
DROP FUNCTION IF EXISTS public._add_to_realtime(regclass) CASCADE;

-- ============================================================
-- 3. REMOVER TABELAS DA PUBLICAÇÃO REALTIME
--    (antes de dropar as tabelas)
-- ============================================================
DO $$
DECLARE
    tbls TEXT[] := ARRAY[
        'cards','human_gates','features','app_settings',
        'card_chat_messages','agent_definitions','card_stage_runs',
        'projects','project_repositories','card_metrics',
        'project_people','project_knowledge','project_learnings',
        'feature_attachments'
    ];
    t TEXT;
BEGIN
    FOREACH t IN ARRAY tbls LOOP
        IF EXISTS (
            SELECT 1 FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = t
        ) THEN
            EXECUTE format('ALTER PUBLICATION supabase_realtime DROP TABLE public.%I', t);
        END IF;
    END LOOP;
END $$;

-- ============================================================
-- 4. DROPAR TABELAS (ordem reversa de dependências FK)
-- ============================================================

-- Nível 6: dependem de chunks, cards, features, projects
DROP TABLE IF EXISTS feature_attachments  CASCADE;
DROP TABLE IF EXISTS project_learnings    CASCADE;
DROP TABLE IF EXISTS project_knowledge    CASCADE;
DROP TABLE IF EXISTS card_metrics         CASCADE;
DROP TABLE IF EXISTS project_people       CASCADE;
DROP TABLE IF EXISTS chunk_runs           CASCADE;
DROP TABLE IF EXISTS artifacts            CASCADE;
DROP TABLE IF EXISTS card_chat_messages   CASCADE;
DROP TABLE IF EXISTS card_stage_runs      CASCADE;

-- Nível 5: dependem de features
DROP TABLE IF EXISTS chunks               CASCADE;
DROP TABLE IF EXISTS human_gates          CASCADE;

-- Nível 4: dependem de features e agents
DROP TABLE IF EXISTS cards                CASCADE;

-- Nível 3: dependem de projects, stages
DROP TABLE IF EXISTS features             CASCADE;
DROP TABLE IF EXISTS agent_definitions    CASCADE;
DROP TABLE IF EXISTS agents               CASCADE;
DROP TABLE IF EXISTS project_repositories CASCADE;
DROP TABLE IF EXISTS app_settings         CASCADE;

-- Nível 2: dependem de teams e users
DROP TABLE IF EXISTS team_members         CASCADE;
DROP TABLE IF EXISTS projects             CASCADE;

-- Nível 1: raiz
DROP TABLE IF EXISTS teams                CASCADE;
DROP TABLE IF EXISTS stages               CASCADE;
DROP TABLE IF EXISTS user_profiles        CASCADE;

-- ============================================================
-- 5. VERIFICAÇÃO FINAL
--    Deve retornar 0 linhas se o rollback foi completo.
-- ============================================================
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
  AND table_name IN (
    'user_profiles','stages','agents','features','cards',
    'human_gates','chunks','chunk_runs','artifacts','webhook_events',
    'app_settings','card_chat_messages','agent_definitions',
    'card_stage_runs','teams','team_members','projects',
    'project_repositories','card_metrics','project_people',
    'project_knowledge','project_learnings','feature_attachments'
  )
ORDER BY table_name;

-- Se a query acima retornar 0 linhas: rollback completo. ✅
-- Se retornar alguma tabela: existe dependência não prevista. Rode novamente com CASCADE.
