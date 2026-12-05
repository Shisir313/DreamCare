"""Private photo storage with optional authenticated Cloudinary assets."""

from pathlib import PurePosixPath
from urllib.parse import unquote, urlparse
from urllib.request import urlopen

from django.conf import settings
from django.core.exceptions import ImproperlyConfigured
from django.core.files.base import ContentFile
from django.core.files.storage import FileSystemStorage, Storage

CLOUDINARY_NAME_PREFIX = "cloudinary/"


class PrivatePhotoStorage(Storage):
    """Keep local uploads compatible while storing new photos privately in Cloudinary."""

    def __init__(self):
        self.local_storage = FileSystemStorage()

    @property
    def cloudinary_enabled(self) -> bool:
        return bool(settings.CLOUDINARY_URL)

    def _cloudinary(self):
        cloudinary_url = settings.CLOUDINARY_URL
        parsed_url = urlparse(cloudinary_url)
        if (
            parsed_url.scheme != "cloudinary"
            or not parsed_url.hostname
            or not parsed_url.username
            or not parsed_url.password
        ):
            raise ImproperlyConfigured(
                "CLOUDINARY_URL must be a Cloudinary URL containing the cloud name, "
                "API key, and API secret."
            )

        try:
            import cloudinary
        except ImportError as exc:
            raise ImproperlyConfigured(
                "Install the backend requirements to use Cloudinary photo storage."
            ) from exc

        cloudinary.config(
            cloud_name=parsed_url.hostname,
            api_key=unquote(parsed_url.username),
            api_secret=unquote(parsed_url.password),
            secure=True,
        )
        return cloudinary

    @staticmethod
    def _is_cloudinary_name(name: str) -> bool:
        return name.startswith(CLOUDINARY_NAME_PREFIX)

    @staticmethod
    def _public_id(name: str) -> str:
        stored_path = name[len(CLOUDINARY_NAME_PREFIX) :]
        return str(PurePosixPath(stored_path).with_suffix(""))

    def get_available_name(self, name: str, max_length: int | None = None) -> str:
        if self.cloudinary_enabled:
            if max_length is not None and len(name) > max_length:
                raise ValueError(f"Photo storage name exceeds max_length={max_length}.")
            return name
        return self.local_storage.get_available_name(name, max_length=max_length)

    def _save(self, name, content):
        if not self.cloudinary_enabled:
            return self.local_storage.save(name, content)

        cloudinary = self._cloudinary()
        normalized_name = name.replace("\\", "/")
        public_id = str(PurePosixPath("dc") / PurePosixPath(normalized_name).with_suffix(""))
        content.seek(0)
        result = cloudinary.uploader.upload(
            content,
            public_id=public_id,
            resource_type="image",
            type="authenticated",
            overwrite=False,
            unique_filename=False,
            use_filename=False,
        )
        returned_public_id = result.get("public_id")
        asset_format = result.get("format")
        if not returned_public_id or not asset_format:
            raise OSError("Cloudinary did not return the uploaded photo identifier.")

        stored_name = f"{CLOUDINARY_NAME_PREFIX}{returned_public_id}.{asset_format}"
        if len(stored_name) > 100:
            cloudinary.uploader.destroy(
                returned_public_id,
                resource_type="image",
                type="authenticated",
            )
            raise OSError("Cloudinary photo storage name exceeds the model field limit.")
        return stored_name

    def _open(self, name, mode="rb"):
        if not self._is_cloudinary_name(name):
            return self.local_storage.open(name, mode)
        if mode not in ("rb", "r"):
            raise ValueError("Private Cloudinary photos can only be opened for reading.")

        cloudinary = self._cloudinary()
        image_format = PurePosixPath(name).suffix.lstrip(".")
        url = cloudinary.CloudinaryImage(self._public_id(name)).build_url(
            format=image_format,
            type="authenticated",
            sign_url=True,
            secure=True,
        )
        with urlopen(url, timeout=30) as response:
            return ContentFile(response.read(), name=name)

    def delete(self, name):
        if not self._is_cloudinary_name(name):
            self.local_storage.delete(name)
            return

        cloudinary = self._cloudinary()
        result = cloudinary.uploader.destroy(
            self._public_id(name),
            resource_type="image",
            type="authenticated",
            invalidate=True,
        )
        if result.get("result") not in {"ok", "not found"}:
            raise OSError("Cloudinary did not confirm photo deletion.")

    def exists(self, name) -> bool:
        if not self._is_cloudinary_name(name):
            return self.local_storage.exists(name)

        cloudinary = self._cloudinary()
        try:
            cloudinary.api.resource(
                self._public_id(name),
                resource_type="image",
                type="authenticated",
            )
        except cloudinary.exceptions.NotFound:
            return False
        return True

    def size(self, name) -> int:
        if not self._is_cloudinary_name(name):
            return self.local_storage.size(name)

        cloudinary = self._cloudinary()
        result = cloudinary.api.resource(
            self._public_id(name),
            resource_type="image",
            type="authenticated",
        )
        return int(result["bytes"])

    def path(self, name) -> str:
        if self._is_cloudinary_name(name):
            raise NotImplementedError("Cloudinary photos do not have a local filesystem path.")
        return self.local_storage.path(name)

    def url(self, name) -> str:
        if self._is_cloudinary_name(name):
            raise NotImplementedError(
                "Private photos must be accessed through the audited photo API."
            )
        return self.local_storage.url(name)
