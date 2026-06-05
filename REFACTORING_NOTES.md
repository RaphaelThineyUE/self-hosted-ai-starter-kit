# Refactored Compose - Key Improvements

## What Changed

### 1. **Named Volumes (No More Mixed Paths)**
```diff
- source: "${DOCKER_VOLUME_ROOT:-D:/DockerVolumes}/n8n"
+ n8n_data:/home/node/.n8n
```
- Replaced all hybrid bind mounts with Docker-managed named volumes
- Eliminates WSL path confusion (D:\ vs /mnt/d/ vs /home/rapha)
- Volumes persist automatically across container restarts
- List volumes: `docker volume ls`

### 2. **Added Resource Limits (Prevents OOM Kills)**
```yaml
deploy:
  resources:
    limits:
      memory: 4G
    reservations:
      memory: 2G
```
- `open-webui-cpu` & `ollama` limited to 4GB (was killing at 137)
- `supabase-meta` limited to 512MB (was killing at 137)
- `postgres` limited to 1.5GB
- Prevents silent OOM kills; containers now fail gracefully with errors
- Monitor: `docker stats`

### 3. **Fixed Healthchecks**
Added or improved healthchecks on:
- `postgres` - now passes so dependents actually wait
- `supabase-auth`, `supabase-realtime`, `supabase-storage` - all have checks
- `qdrant`, `supabase-imgproxy`, `supabase-meta`, `supabase-studio`, `supabase-kong`
- Dependencies now correctly chain: postgres → auth, rest, realtime → kong

### 4. **Secrets Moved to `.env`**
**CRITICAL**: Create `.env` from `.env.example`:
```bash
cp .env.example .env
# Edit .env with ACTUAL secrets (not placeholders)
# Never commit .env to git
```
Add to `.gitignore`:
```
.env
.env.local
.env.*.local
```

### 5. **Unified Service Startup**
- Removed redundant bind mounts
- Consistent `restart: unless-stopped` across all services
- All environment variables now use `${VAR}` substitution from `.env`
- Removed hardcoded defaults in compose; moved to `.env.example` with clear comments

### 6. **Improved Container Naming**
- All containers now have explicit `container_name` (no auto-generated names)
- Easier to reference in logs: `docker logs n8n` vs `docker logs self-hosted-ai-starter-kit_n8n_1`

### 7. **Added .dockerignore**
- Reduces build context and layer size
- Excludes secrets, logs, git history

---

## Setup Instructions

### Step 1: Configure Secrets
```bash
cp .env.example .env
# Edit .env - replace all "change-me-*" values with ACTUAL secrets
# Generate secure values:
#   Passwords: openssl rand -hex 16
#   JWT/Keys: openssl rand -base64 32
```

### Step 2: Start Services
```bash
# CPU mode (default)
docker compose -f docker-compose.refactored.yml --profile cpu up -d

# GPU NVIDIA
docker compose -f docker-compose.refactored.yml --profile gpu-nvidia up -d

# GPU AMD
docker compose -f docker-compose.refactored.yml --profile gpu-amd up -d
```

### Step 3: Verify Health
```bash
docker compose -f docker-compose.refactored.yml ps
docker stats  # Monitor memory usage
```

---

## Key Commands

### View Logs
```bash
# All services
docker compose -f docker-compose.refactored.yml logs -f

# Single service
docker compose -f docker-compose.refactored.yml logs -f postgres
docker compose -f docker-compose.refactored.yml logs -f n8n
docker compose -f docker-compose.refactored.yml logs -f supabase-db
```

### Stop & Clean
```bash
# Stop (data persists in volumes)
docker compose -f docker-compose.refactored.yml down

# Stop + remove volumes (WARNING: deletes all data!)
docker compose -f docker-compose.refactored.yml down -v

# Remove unused volumes
docker volume prune
```

### Debug Service Health
```bash
# Check which services are unhealthy
docker compose -f docker-compose.refactored.yml ps

# Inspect a container
docker inspect n8n

# Enter a running container
docker exec -it postgres psql -U rapha -d n8n
docker exec -it n8n sh
```

### Check Memory Usage
```bash
docker stats --no-stream
```
If any container is near its limit, increase the `deploy.resources.limits.memory` value.

---

## Common Issues & Fixes

### Issue: `supabase-db` exits with code 127 (command not found)
- **Fix**: Ensure `supabase-db` image is pulled: `docker pull supabase/postgres:15.8.1.085`
- **Fix**: Check volume mounts - init SQL files must exist

### Issue: `open-webui-cpu` exits with code 137 (OOM)
- **Fix**: Increased memory limit from default to 4GB in refactored compose
- **Monitor**: `docker stats`
- **If still fails**: Increase further or reduce other services' limits

### Issue: Services depend on `service_healthy: false`
- **Fix**: All healthchecks are now properly configured
- **Verify**: `docker compose ps` shows all services as healthy (green checkmark)

### Issue: Ports already in use
- **Ports used**: 5432 (postgres), 5678 (n8n), 3000 (open-webui), 3001 (studio), 6333 (qdrant), 11434 (ollama), 54321 (kong), 54323 (kong ssl), 54322 (supabase-db)
- **Fix**: Change port mapping in compose or stop conflicting services

### Issue: Secrets visible in `docker inspect`
- **Fix**: All secrets now loaded from `.env` file marked as `required: true`
- **Verify**: `docker inspect n8n | grep N8N_ENCRYPTION_KEY` should show the value (this is expected; never expose the container to untrusted users)

---

## Backup & Restore

### Backup Data
```bash
docker run --rm -v postgres_data:/data -v $(pwd)/backups:/backup \
  alpine tar czf /backup/postgres-$(date +%Y%m%d).tar.gz -C /data .
```

### Restore Data
```bash
docker run --rm -v postgres_data:/data -v $(pwd)/backups:/backup \
  alpine tar xzf /backup/postgres-YYYYMMDD.tar.gz -C /data
```

---

## Migration from Old Compose

If you were using the old compose with bind mounts:

1. **Backup old data** (if any bind mounts contained important data):
   ```bash
   cp -r /home/rapha/docker-volumes ~/docker-volumes-backup-$(date +%Y%m%d)
   ```

2. **Use new refactored compose**:
   ```bash
   docker compose -f docker-compose.refactored.yml --profile cpu up -d
   ```

3. **Verify all services are healthy**:
   ```bash
   docker compose -f docker-compose.refactored.yml ps
   ```

4. **If data needs migration from old bind mount → named volume**:
   ```bash
   # Copy from old location to new volume
   docker run --rm -v old_bind_mount:/old -v new_volume:/new \
     alpine cp -r /old/. /new/
   ```

---

## Next Steps

1. ✅ Rename `docker-compose.refactored.yml` → `docker-compose.yml` once verified
2. ✅ Add `.env` to `.gitignore`
3. ✅ Create GitHub Actions workflow to validate compose syntax
4. ✅ Set up automated backups for named volumes
5. ✅ Document any custom environment variables your team uses
