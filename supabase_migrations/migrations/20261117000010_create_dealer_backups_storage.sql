-- 20261117000010_create_dealer_backups_storage.sql
-- CT-086: private, owner-scoped Storage for independent backup snapshots.

INSERT INTO storage.buckets (id, name, public)
VALUES ('dealer-backups', 'dealer-backups', false)
ON CONFLICT (id) DO UPDATE
SET public = false;

CREATE POLICY "Dealers list own backup snapshots"
    ON storage.objects
    FOR SELECT
    TO authenticated
    USING (
        bucket_id = 'dealer-backups'
        AND (storage.foldername(name))[1] = (SELECT auth.uid()::text)
    );

CREATE POLICY "Dealers create own backup snapshots"
    ON storage.objects
    FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'dealer-backups'
        AND (storage.foldername(name))[1] = (SELECT auth.uid()::text)
    );

CREATE POLICY "Dealers update own backup snapshots"
    ON storage.objects
    FOR UPDATE
    TO authenticated
    USING (
        bucket_id = 'dealer-backups'
        AND (storage.foldername(name))[1] = (SELECT auth.uid()::text)
    )
    WITH CHECK (
        bucket_id = 'dealer-backups'
        AND (storage.foldername(name))[1] = (SELECT auth.uid()::text)
    );

CREATE POLICY "Dealers delete own backup snapshots"
    ON storage.objects
    FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'dealer-backups'
        AND (storage.foldername(name))[1] = (SELECT auth.uid()::text)
    );
