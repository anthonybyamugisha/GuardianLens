from django.conf import settings
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.tokens import default_token_generator
from django.core.exceptions import ValidationError as DjangoValidationError
from django.core.mail import send_mail
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer
from rest_framework_simplejwt.views import TokenObtainPairView

from accounts.models import User
from accounts.serializers import (
    ChangePasswordSerializer,
    RegisterSerializer,
    UserSerializer,
)


class RegisterView(generics.CreateAPIView):
    queryset = User.objects.all()
    serializer_class = RegisterSerializer
    permission_classes = [permissions.AllowAny]


class MeView(generics.RetrieveUpdateAPIView):
    serializer_class = UserSerializer

    def get_object(self):
        return self.request.user


class ChangePasswordView(generics.GenericAPIView):
    serializer_class = ChangePasswordSerializer

    def post(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response({"detail": "Password updated."}, status=status.HTTP_200_OK)


class GuardianLensTokenObtainPairSerializer(TokenObtainPairSerializer):
    def validate(self, attrs):
        data = super().validate(attrs)
        data["user"] = UserSerializer(self.user, context=self.context).data
        return data


class GuardianLensTokenObtainPairView(TokenObtainPairView):
    serializer_class = GuardianLensTokenObtainPairSerializer


class PasswordResetRequestView(APIView):
    """Email a single-use reset code to the account's email address."""

    permission_classes = [permissions.AllowAny]

    def post(self, request, *args, **kwargs):
        email = str(request.data.get("email", "")).strip().lower()
        user = User.objects.filter(email__iexact=email).first()
        if user is not None:
            token = default_token_generator.make_token(user)
            send_mail(
                subject="Reset your GuardianLens password",
                message=(
                    "Use this code in the GuardianLens parent app to choose a "
                    f"new password:\n\n{token}\n\n"
                    "The code expires soon and can only be used once."
                ),
                from_email=settings.DEFAULT_FROM_EMAIL,
                recipient_list=[user.email],
                fail_silently=True,
            )
        # Always answer the same way so accounts cannot be enumerated.
        return Response(
            {"detail": "If that email has an account, a reset code was sent."},
            status=status.HTTP_200_OK,
        )


class PasswordResetConfirmView(APIView):
    """Exchange the emailed code and email address for a new password."""

    permission_classes = [permissions.AllowAny]

    def post(self, request, *args, **kwargs):
        email = str(request.data.get("email", "")).strip().lower()
        token = str(request.data.get("token", "")).strip()
        new_password = request.data.get("new_password")

        if not email or not token or not isinstance(new_password, str):
            return Response(
                {"detail": "Email, reset code and new password are required."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        user = User.objects.filter(email__iexact=email).first()
        if user is None or not default_token_generator.check_token(user, token):
            return Response(
                {"detail": "That reset code is invalid or has expired."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        if len(new_password) < 8:
            return Response(
                {"new_password": "Password must be at least 8 characters."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            validate_password(new_password, user)
        except DjangoValidationError as error:
            return Response(
                {"new_password": list(error.messages)},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user.set_password(new_password)
        user.save(update_fields=["password"])
        return Response({"detail": "Password reset."}, status=status.HTTP_200_OK)


class DeleteAccountView(APIView):
    """Permanently delete the parent's account after password confirmation."""

    def post(self, request, *args, **kwargs):
        password = request.data.get("password", "")
        if not isinstance(password, str) or not request.user.check_password(password):
            return Response(
                {"password": "Your password is incorrect."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        request.user.delete()
        return Response({"detail": "Account deleted."}, status=status.HTTP_200_OK)