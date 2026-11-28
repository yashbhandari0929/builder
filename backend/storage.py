import os
import shutil
import uuid
from typing import Optional

# Cloud storage configuration via environment variables
STORAGE_TYPE = os.getenv("STORAGE_TYPE", "local").lower() # 'local', 's3', 'gcs'
S3_BUCKET = os.getenv("S3_BUCKET", "")
S3_REGION = os.getenv("S3_REGION", "us-east-1")
S3_ACCESS_KEY = os.getenv("S3_ACCESS_KEY", "")
S3_SECRET_KEY = os.getenv("S3_SECRET_KEY", "")
S3_ENDPOINT_URL = os.getenv("S3_ENDPOINT_URL", "") # e.g. for Cloudflare R2, MinIO, or Supabase

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
LOCAL_UPLOAD_DIR = os.getenv("UPLOAD_DIR", os.path.join(BASE_DIR, "uploads"))
LOCAL_PO_DIR = os.getenv("PO_DIR", os.path.join(BASE_DIR, "generated_pos"))

os.makedirs(LOCAL_UPLOAD_DIR, exist_ok=True)
os.makedirs(LOCAL_PO_DIR, exist_ok=True)

class StorageManager:
    def __init__(self):
        self.storage_type = STORAGE_TYPE
        self.s3_client = None
        if self.storage_type == "s3" and S3_BUCKET:
            try:
                import boto3
                session = boto3.session.Session()
                self.s3_client = session.client(
                    's3',
                    region_name=S3_REGION,
                    aws_access_key_id=S3_ACCESS_KEY,
                    aws_secret_access_key=S3_SECRET_KEY,
                    endpoint_url=S3_ENDPOINT_URL if S3_ENDPOINT_URL else None
                )
            except Exception as e:
                print(f"[StorageManager] S3 initialization failed, falling back to local: {e}")
                self.storage_type = "local"

    def save_file(self, content_bytes: bytes, filename: str, subfolder: str = "uploads") -> str:
        """
        Saves file either to persistent local storage or remote cloud object store.
        Returns the public/accessible URL path.
        """
        safe_name = f"{uuid.uuid4().hex[:8]}_{os.path.basename(filename)}"
        
        # Local persistent write
        target_dir = LOCAL_UPLOAD_DIR if subfolder == "uploads" else LOCAL_PO_DIR
        os.makedirs(target_dir, exist_ok=True)
        local_filepath = os.path.join(target_dir, safe_name)
        
        with open(local_filepath, "wb") as f:
            f.write(content_bytes)

        # Cloud sync if enabled
        if self.storage_type == "s3" and self.s3_client:
            try:
                key = f"{subfolder}/{safe_name}"
                self.s3_client.put_object(
                    Bucket=S3_BUCKET,
                    Key=key,
                    Body=content_bytes
                )
                if S3_ENDPOINT_URL:
                    return f"{S3_ENDPOINT_URL}/{S3_BUCKET}/{key}"
                return f"https://{S3_BUCKET}.s3.{S3_REGION}.amazonaws.com/{key}"
            except Exception as e:
                print(f"[StorageManager] Cloud upload error: {e}")

        # Return standardized web path
        if subfolder == "uploads":
            return f"/static/uploads/{safe_name}"
        else:
            return f"/static/pos/{safe_name}"

storage = StorageManager()
