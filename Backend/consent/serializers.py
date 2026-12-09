"""Serializers for consent management APIs."""

from rest_framework import serializers

from consent.models import ConsentPolicy, ConsentRecord


class ConsentPolicySerializer(serializers.ModelSerializer):
    """Serializer for consent policies with per-user acceptance status."""

    is_accepted = serializers.SerializerMethodField()

    class Meta:
        model = ConsentPolicy
        fields = (
            "id",
            "policy_type",
            "version",
            "title",
            "summary",
            "document_url",
            "is_mandatory",
            "is_active",
            "is_accepted",
        )

    def get_is_accepted(self, obj) -> bool:
        """Return whether the requesting user has accepted this specific policy version."""
        # Guard against missing request context (e.g., OpenAPI schema generation) or anonymous users.
        user = self.context.get("request").user if "request" in self.context else None
        if not user or not user.is_authenticated:
            return False
        return ConsentRecord.objects.filter(
            user=user,
            policy_type=obj.policy_type,
            policy_version=obj.version,
        ).exists()


class PolicyAcceptItemSerializer(serializers.Serializer):
    """Serializer for a single policy type and version pair to accept."""

    policy_type = serializers.CharField(max_length=50)
    version = serializers.CharField(max_length=20)


class AcceptConsentRequestSerializer(serializers.Serializer):
    """Request payload serializer for accepting one or more policies."""

    consents = PolicyAcceptItemSerializer(many=True)


class ConsentStatusResponseSerializer(serializers.Serializer):
    """Response serializer summarizing compliance and remaining mandatory policies."""

    has_current_consent = serializers.BooleanField()
    missing_policies = ConsentPolicySerializer(many=True)
