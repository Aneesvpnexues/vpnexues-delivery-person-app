import '../l10n/generated/app_localizations.dart';

/// Localized label for an order, document, payout or partner status.
String statusText(AppLocalizations l, String status) => switch (status) {
      'assigned' => l.statusAssigned,
      'accepted' => l.statusAccepted,
      'at_pickup' => l.statusAtPickup,
      'picked_up' => l.statusPickedUp,
      'arrived' => l.statusArrived,
      'delivered' => l.statusDelivered,
      'cancelled' => l.statusCancelled,
      'not_started' => l.statusNotStarted,
      'in_review' => l.statusInReview,
      'verified' => l.statusVerified,
      'rejected' => l.statusRejected,
      'pending' => l.statusPending,
      'open' => l.statusOpen,
      'resolved' => l.statusResolved,
      'closed' => l.statusClosed,
      'active' => l.statusActive,
      'suspended' => l.statusSuspended,
      'deactivated' => l.statusDeactivated,
      'paid' => l.statusPaid,
      'processing' => l.statusProcessing,
      'failed' => l.statusFailed,
      'instant' => l.statusInstant,
      'weekly' => l.statusWeekly,
      _ => status.replaceAll('_', ' '),
    };

String docText(AppLocalizations l, String type) => switch (type) {
      'aadhaar' => l.docAadhaar,
      'pan' => l.docPan,
      'driving_licence' => l.docDrivingLicence,
      'vehicle_rc' => l.docVehicleRc,
      'vehicle_insurance' => l.docVehicleInsurance,
      'pucc' => l.docPucc,
      'police_verification' => l.docPoliceVerification,
      'selfie' => l.docSelfie,
      _ => type.replaceAll('_', ' '),
    };

String vehicleText(AppLocalizations l, String type) => switch (type) {
      'motorbike' => l.vehicleMotorbike,
      'scooter' => l.vehicleScooter,
      'electric_scooter' => l.vehicleElectricScooter,
      'bicycle' => l.vehicleBicycle,
      _ => type.replaceAll('_', ' '),
    };

String ledgerText(AppLocalizations l, String type) => switch (type) {
      'delivery_base' => l.ledgerDeliveryBase,
      'delivery_distance' => l.ledgerDeliveryDistance,
      'tip' => l.ledgerTip,
      'bonus' => l.ledgerBonus,
      'incentive' => l.ledgerIncentive,
      'deduction' => l.ledgerDeduction,
      'adjustment' => l.ledgerAdjustment,
      'payout' => l.ledgerPayout,
      'payout_fee' => l.ledgerPayoutFee,
      _ => type.replaceAll('_', ' '),
    };

String langText(AppLocalizations l, String code) => switch (code) {
      'ta' => l.langTamil,
      'si' => l.langSinhala,
      'hi' => l.langHindi,
      'ml' => l.langMalayalam,
      'te' => l.langTelugu,
      'kn' => l.langKannada,
      'ms' => l.langMalay,
      'ms_SG' => l.langMalaySingapore,
      _ => l.langEnglish,
    };
