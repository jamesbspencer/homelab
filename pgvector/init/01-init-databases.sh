#!/bin/bash
set -e

# Enable vector extension on primary database
echo "Enabling pgvector extension on primary database '$POSTGRES_DB'..."
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE EXTENSION IF NOT EXISTS vector;
EOSQL

# Conditionally provision dedicated database & user for Hindsight
if [ -n "$HINDSIGHT_POSTGRES_DB" ]; then
    HINDSIGHT_USER="${HINDSIGHT_POSTGRES_USER:-hindsight}"
    HINDSIGHT_PASS="${HINDSIGHT_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$HINDSIGHT_USER' and database '$HINDSIGHT_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$HINDSIGHT_USER') THEN
                CREATE ROLE "$HINDSIGHT_USER" WITH LOGIN PASSWORD '$HINDSIGHT_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$HINDSIGHT_POSTGRES_DB" OWNER "$HINDSIGHT_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$HINDSIGHT_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$HINDSIGHT_POSTGRES_DB" TO "$HINDSIGHT_USER";
EOSQL

    echo "Enabling pgvector extension on '$HINDSIGHT_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$HINDSIGHT_POSTGRES_DB" <<-EOSQL
        CREATE EXTENSION IF NOT EXISTS vector;
EOSQL
fi

# Conditionally provision dedicated database & user for LiteLLM (Legacy / Archived - Replaced by OmniRoute SQLite)
if [ -n "$LITELLM_POSTGRES_DB" ]; then
    LITELLM_USER="${LITELLM_POSTGRES_USER:-litellm}"
    LITELLM_PASS="${LITELLM_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$LITELLM_USER' and database '$LITELLM_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$LITELLM_USER') THEN
                CREATE ROLE "$LITELLM_USER" WITH LOGIN PASSWORD '$LITELLM_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$LITELLM_POSTGRES_DB" OWNER "$LITELLM_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$LITELLM_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$LITELLM_POSTGRES_DB" TO "$LITELLM_USER";
EOSQL

    echo "Enabling pgvector extension on '$LITELLM_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$LITELLM_POSTGRES_DB" <<-EOSQL
        CREATE EXTENSION IF NOT EXISTS vector;
EOSQL
fi

# Conditionally provision dedicated database & user for Authentik
if [ -n "$AUTHENTIK_POSTGRES_DB" ]; then
    AUTHENTIK_USER="${AUTHENTIK_POSTGRES_USER:-authentik}"
    AUTHENTIK_PASS="${AUTHENTIK_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$AUTHENTIK_USER' and database '$AUTHENTIK_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$AUTHENTIK_USER') THEN
                CREATE ROLE "$AUTHENTIK_USER" WITH LOGIN PASSWORD '$AUTHENTIK_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$AUTHENTIK_POSTGRES_DB" OWNER "$AUTHENTIK_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$AUTHENTIK_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$AUTHENTIK_POSTGRES_DB" TO "$AUTHENTIK_USER";
EOSQL
fi

# Conditionally provision dedicated database & user for Gitea
if [ -n "$GITEA_POSTGRES_DB" ]; then
    GITEA_USER="${GITEA_POSTGRES_USER:-gitea}"
    GITEA_PASS="${GITEA_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$GITEA_USER' and database '$GITEA_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$GITEA_USER') THEN
                CREATE ROLE "$GITEA_USER" WITH LOGIN PASSWORD '$GITEA_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$GITEA_POSTGRES_DB" OWNER "$GITEA_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$GITEA_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$GITEA_POSTGRES_DB" TO "$GITEA_USER";
EOSQL
fi

# Conditionally provision dedicated database & user for Memlord (Legacy / Archived - Consolidated into Open WebUI)
if [ -n "$MEMLORD_POSTGRES_DB" ]; then
    MEMLORD_USER="${MEMLORD_POSTGRES_USER:-memlord}"
    MEMLORD_PASS="${MEMLORD_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$MEMLORD_USER' and database '$MEMLORD_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$MEMLORD_USER') THEN
                CREATE ROLE "$MEMLORD_USER" WITH LOGIN PASSWORD '$MEMLORD_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$MEMLORD_POSTGRES_DB" OWNER "$MEMLORD_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$MEMLORD_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$MEMLORD_POSTGRES_DB" TO "$MEMLORD_USER";
EOSQL

    echo "Enabling pgvector extension on '$MEMLORD_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$MEMLORD_POSTGRES_DB" <<-EOSQL
        CREATE EXTENSION IF NOT EXISTS vector;
EOSQL
fi

# Conditionally provision dedicated database & user for Open WebUI
if [ -n "$OPENWEBUI_POSTGRES_DB" ]; then
    OPENWEBUI_USER="${OPENWEBUI_POSTGRES_USER:-openwebui}"
    OPENWEBUI_PASS="${OPENWEBUI_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$OPENWEBUI_USER' and database '$OPENWEBUI_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$OPENWEBUI_USER') THEN
                CREATE ROLE "$OPENWEBUI_USER" WITH LOGIN PASSWORD '$OPENWEBUI_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$OPENWEBUI_POSTGRES_DB" OWNER "$OPENWEBUI_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$OPENWEBUI_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$OPENWEBUI_POSTGRES_DB" TO "$OPENWEBUI_USER";
EOSQL

    echo "Enabling pgvector extension on '$OPENWEBUI_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$OPENWEBUI_POSTGRES_DB" <<-EOSQL
        CREATE EXTENSION IF NOT EXISTS vector;
EOSQL
fi

# Conditionally provision dedicated vector database for Open WebUI External Knowledge / RAG
if [ -n "$OPENWEBUI_KNOWLEDGE_POSTGRES_DB" ]; then
    OPENWEBUI_USER="${OPENWEBUI_POSTGRES_USER:-openwebui}"

    echo "Provisioning dedicated knowledge database '$OPENWEBUI_KNOWLEDGE_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        SELECT 'CREATE DATABASE "$OPENWEBUI_KNOWLEDGE_POSTGRES_DB" OWNER "$OPENWEBUI_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$OPENWEBUI_KNOWLEDGE_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$OPENWEBUI_KNOWLEDGE_POSTGRES_DB" TO "$OPENWEBUI_USER";
EOSQL

    echo "Enabling pgvector extension on '$OPENWEBUI_KNOWLEDGE_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$OPENWEBUI_KNOWLEDGE_POSTGRES_DB" <<-EOSQL
        CREATE EXTENSION IF NOT EXISTS vector;
        GRANT ALL ON SCHEMA public TO "$OPENWEBUI_USER";
EOSQL
fi

# Conditionally provision dedicated database & user for Paperless-ngx
if [ -n "$PAPERLESS_POSTGRES_DB" ]; then
    PAPERLESS_USER="${PAPERLESS_POSTGRES_USER:-paperless}"
    PAPERLESS_PASS="${PAPERLESS_POSTGRES_PASSWORD:-$POSTGRES_PASSWORD}"

    echo "Provisioning dedicated user '$PAPERLESS_USER' and database '$PAPERLESS_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
        DO \$\$
        BEGIN
            IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = '$PAPERLESS_USER') THEN
                CREATE ROLE "$PAPERLESS_USER" WITH LOGIN PASSWORD '$PAPERLESS_PASS';
            END IF;
        END
        \$\$;
        SELECT 'CREATE DATABASE "$PAPERLESS_POSTGRES_DB" OWNER "$PAPERLESS_USER"'
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '$PAPERLESS_POSTGRES_DB')\gexec
        GRANT ALL PRIVILEGES ON DATABASE "$PAPERLESS_POSTGRES_DB" TO "$PAPERLESS_USER";
        GRANT ALL ON SCHEMA public TO "$PAPERLESS_USER";
EOSQL
fi

# Conditionally provision dedicated database & user for context-vault (memd)
if [ -n "$MEMD_POSTGRES_DB" ]; then
    MEMD_USER="${MEMD_POSTGRES_USER:-memd}"
    : "${MEMD_POSTGRES_PASSWORD:?MEMD_POSTGRES_PASSWORD must be set when MEMD_POSTGRES_DB is set}"

    echo "Provisioning dedicated user '$MEMD_USER' and database '$MEMD_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
        -v memd_user="$MEMD_USER" -v memd_pass="$MEMD_POSTGRES_PASSWORD" -v memd_db="$MEMD_POSTGRES_DB" <<-EOSQL
        SELECT format('CREATE ROLE %I WITH LOGIN PASSWORD %L', :'memd_user', :'memd_pass')
        WHERE NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = :'memd_user')\gexec
        SELECT format('ALTER ROLE %I WITH LOGIN PASSWORD %L', :'memd_user', :'memd_pass')\gexec
        SELECT format('CREATE DATABASE %I OWNER %I TEMPLATE template0', :'memd_db', :'memd_user')
        WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'memd_db')\gexec
        SELECT format('GRANT ALL PRIVILEGES ON DATABASE %I TO %I', :'memd_db', :'memd_user')\gexec
EOSQL

    echo "Enabling vector and pgcrypto extensions on '$MEMD_POSTGRES_DB'..."
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$MEMD_POSTGRES_DB" \
        -v memd_user="$MEMD_USER" <<-EOSQL
        CREATE EXTENSION IF NOT EXISTS vector;
        CREATE EXTENSION IF NOT EXISTS pgcrypto;
        SELECT format('GRANT ALL ON SCHEMA public TO %I', :'memd_user')\gexec
EOSQL
fi

echo "pgvector initialization completed successfully."


