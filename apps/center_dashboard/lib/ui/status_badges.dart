import 'package:flutter/material.dart';
import 'package:thanawia/data/models/booking.dart';
import 'package:thanawia/data/models/registration.dart';
import 'package:thanawia/design_system/widgets/app_badges.dart';
import 'package:thanawia/display/proto_format.dart';

/// The booking states of the server contract, with the student app's words
/// (pending is "Awaiting confirmation", never "confirmed").
class BookingStatusBadge extends StatelessWidget {
  const BookingStatusBadge(this.view, {super.key});

  final BookingView view;

  @override
  Widget build(BuildContext context) => AppStatusBadge(
    label: bookingViewLabel(view),
    tone: switch (view) {
      BookingView.confirmed => AppBadgeTone.success,
      BookingView.awaiting => AppBadgeTone.info,
      BookingView.rejected => AppBadgeTone.error,
      BookingView.expired => AppBadgeTone.warning,
      _ => AppBadgeTone.neutral,
    },
  );
}

class RegistrationStatusBadge extends StatelessWidget {
  const RegistrationStatusBadge(this.registration, {super.key});

  final Registration registration;

  @override
  Widget build(BuildContext context) => AppStatusBadge(
    label: registrationStatusLabel(registration),
    tone: switch (registration.status) {
      RegistrationStatus.confirmed => AppBadgeTone.success,
      RegistrationStatus.rejected => AppBadgeTone.error,
      RegistrationStatus.canceled => AppBadgeTone.neutral,
      _ => AppBadgeTone.info,
    },
  );
}
