import 'package:flutter/material.dart';

import '../../shared/models/emergency_event.dart';
import '../../shared/models/vessel_status.dart';
import 'app_colors.dart';

extension VesselStatusStyle on VesselStatus {
  /// Marker / accent colour: blue normal, red emergency, orange stale,
  /// grey offline.
  Color get color => switch (this) {
        VesselStatus.normal => AppColors.primary,
        VesselStatus.emergency => AppColors.emergency,
        VesselStatus.stale => AppColors.warning,
        VesselStatus.offline => AppColors.offline,
      };

  Color get softColor => switch (this) {
        VesselStatus.normal => AppColors.primarySoft,
        VesselStatus.emergency => AppColors.emergencySoft,
        VesselStatus.stale => AppColors.warningSoft,
        VesselStatus.offline => AppColors.offlineSoft,
      };

  /// Text colour on [softColor] with sufficient contrast.
  Color get textColor => switch (this) {
        VesselStatus.normal => AppColors.primary,
        VesselStatus.emergency => AppColors.emergency,
        VesselStatus.stale => AppColors.warningText,
        VesselStatus.offline => AppColors.textSecondary,
      };

  IconData get icon => switch (this) {
        VesselStatus.normal => Icons.sailing_outlined,
        VesselStatus.emergency => Icons.sos_rounded,
        VesselStatus.stale => Icons.schedule_rounded,
        VesselStatus.offline => Icons.portable_wifi_off_rounded,
      };
}

extension EmergencyStatusStyle on EmergencyStatus {
  Color get color => switch (this) {
        EmergencyStatus.active => AppColors.emergency,
        EmergencyStatus.acknowledged => AppColors.emergency,
        EmergencyStatus.handling => AppColors.warningText,
        EmergencyStatus.resolved => AppColors.success,
      };

  Color get softColor => switch (this) {
        EmergencyStatus.active => AppColors.emergencySoft,
        EmergencyStatus.acknowledged => AppColors.emergencySoft,
        EmergencyStatus.handling => AppColors.warningSoft,
        EmergencyStatus.resolved => AppColors.successSoft,
      };
}
