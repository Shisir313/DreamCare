"""Admin configuration for payment orders, attempts, and audit ledger."""

from django.contrib import admin

from payments.models import PaymentAttempt, PaymentOrder, PaymentStatusHistory


class PaymentAttemptInline(admin.TabularInline):
    """Read-only inline displaying gateway checkout attempts on an order."""

    model = PaymentAttempt
    extra = 0
    readonly_fields = [
        "gateway",
        "attempt_reference",
        "gateway_transaction_id",
        "status",
        "amount_paisa",
        "created_at",
    ]
    # Preserve attempt records for payment auditability
    can_delete = False


class PaymentStatusHistoryInline(admin.TabularInline):
    """Read-only inline displaying immutable status transitions on an order."""

    model = PaymentStatusHistory
    extra = 0
    readonly_fields = ["from_status", "to_status", "reason", "created_at"]
    # Audit history entries must never be deleted from admin
    can_delete = False


@admin.register(PaymentOrder)
class PaymentOrderAdmin(admin.ModelAdmin):
    """Admin interface for inspecting customer payment orders."""
    list_display = [
        "id",
        "user_email",
        "plan_name",
        "amount_npr",
        "status",
        "created_at",
    ]
    list_filter = ["status", "created_at"]
    search_fields = ["id", "user__email", "user__name", "idempotency_key"]
    readonly_fields = ["id", "idempotency_key", "created_at", "updated_at"]
    inlines = [PaymentAttemptInline, PaymentStatusHistoryInline]

    def user_email(self, obj):
        """Return the owning user's email address for list display."""
        return obj.user.email

    def plan_name(self, obj):
        """Return the associated membership plan name, or '-' for non-plan orders."""
        return obj.plan.name if obj.plan else "-"

    def amount_npr(self, obj):
        """Format order amount from paisa to whole Nepali Rupees."""
        return f"Rs {obj.amount_paisa // 100}"


@admin.register(PaymentAttempt)
class PaymentAttemptAdmin(admin.ModelAdmin):
    """Admin interface for auditing individual gateway payment attempts."""
    list_display = [
        "id",
        "order_id",
        "gateway",
        "attempt_reference",
        "gateway_transaction_id",
        "status",
        "amount_npr",
        "created_at",
    ]
    list_filter = ["gateway", "status", "created_at"]
    search_fields = [
        "attempt_reference",
        "gateway_transaction_id",
        "order__id",
        "order__user__email",
    ]
    readonly_fields = [
        "order",
        "gateway",
        "attempt_reference",
        "gateway_transaction_id",
        "status",
        "amount_paisa",
        "gateway_response_raw",
        "created_at",
        "updated_at",
    ]

    def order_id(self, obj):
        """Return the parent order UUID for list display."""
        return obj.order.id

    def amount_npr(self, obj):
        """Format attempt amount from paisa to whole Nepali Rupees."""
        return f"Rs {obj.amount_paisa // 100}"
