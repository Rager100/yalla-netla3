// ignore_for_file: constant_identifier_names
import 'package:flutter/cupertino.dart';

/// Every icon the app draws itself, in one place. The names match the
/// CupertinoIcons they replaced, so a screen reads `AppIcons.heart_fill`.
/// Phosphor icon fonts (MIT, bundled in assets/fonts): rounded, even strokes and real fill variants, close to the
/// current iPhone symbols. The tab bar and the settings rows still use the
/// system's own SF Symbols on iOS (see TileIcon); the chevrons stay
/// CupertinoIcons because they flip for right-to-left.
class AppIcons {
  AppIcons._();

  static const _regular = 'PhosphorRegular';
  static const _fill = 'PhosphorFill';
  static const _bold = 'PhosphorBold';

  // chevrons: direction-aware system glyphs
  static const IconData chevron_forward = CupertinoIcons.chevron_forward;
  static const IconData chevron_right = CupertinoIcons.chevron_right;
  static const IconData chevron_left = CupertinoIcons.chevron_left;
  static const IconData right_chevron = CupertinoIcons.right_chevron;
  static const IconData left_chevron = CupertinoIcons.left_chevron;

  // the owner's reference images: tab bar, header and rewards
  static const IconData review_line = IconData(0xe3ae, fontFamily: _regular);
  static const IconData user_plus = IconData(0xe4d0, fontFamily: _regular);
  static const IconData home = IconData(0xe2c2, fontFamily: _regular);
  static const IconData home_fill = IconData(0xe2c2, fontFamily: _fill);
  static const IconData pin = IconData(0xe316, fontFamily: _regular);
  static const IconData pin_fill = IconData(0xe316, fontFamily: _fill);
  static const IconData rewards = IconData(0xe0ea, fontFamily: _regular);
  static const IconData rewards_fill = IconData(0xe0ea, fontFamily: _fill);
  static const IconData user = IconData(0xe4c2, fontFamily: _regular);
  static const IconData user_fill = IconData(0xe4c2, fontFamily: _fill);
  static const IconData bell_line = IconData(0xe0ce, fontFamily: _regular);
  static const IconData star_four = IconData(0xe6a4, fontFamily: _regular);
  static const IconData star_four_fill = IconData(0xe6a4, fontFamily: _fill);
  static const IconData fork_knife = IconData(0xe262, fontFamily: _regular);
  static const IconData star_line = IconData(0xe46a, fontFamily: _regular);
  static const IconData image_line = IconData(0xe2ca, fontFamily: _regular);
  static const IconData video_line = IconData(0xe4da, fontFamily: _regular);
  static const IconData coins = IconData(0xe1de, fontFamily: _regular);
  static const IconData ticket_line = IconData(0xe490, fontFamily: _regular);
  static const IconData racquet = IconData(0xee02, fontFamily: _regular);
  static const IconData calendar_check = IconData(0xe712, fontFamily: _regular);
  static const IconData check_circle = IconData(0xe184, fontFamily: _regular);
  static const IconData arrow_right = IconData(0xe06c, fontFamily: _regular, matchTextDirection: true);

  static const IconData arrow_turn_up_right = IconData(0xe026, fontFamily: _bold);
  static const IconData arrow_up = IconData(0xe08e, fontFamily: _bold);
  static const IconData battery_charging = IconData(0xe0ba, fontFamily: _regular);
  static const IconData bell_fill = IconData(0xe0ce, fontFamily: _fill);
  static const IconData bolt = IconData(0xe2de, fontFamily: _regular);
  static const IconData bolt_fill = IconData(0xe2de, fontFamily: _fill);
  static const IconData bookmark = IconData(0xe0ea, fontFamily: _regular);
  static const IconData building_2_fill = IconData(0xe102, fontFamily: _fill);
  static const IconData calendar = IconData(0xe10a, fontFamily: _regular);
  static const IconData calendar_badge_plus = IconData(0xe714, fontFamily: _regular);
  static const IconData camera = IconData(0xe10e, fontFamily: _regular);
  static const IconData car_fill = IconData(0xe112, fontFamily: _fill);
  static const IconData chart_bar_alt_fill = IconData(0xe150, fontFamily: _fill);
  static const IconData chat_bubble_fill = IconData(0xe168, fontFamily: _fill);
  static const IconData chat_bubble_text_fill = IconData(0xe17a, fontFamily: _fill);
  static const IconData checkmark_alt = IconData(0xe182, fontFamily: _bold);
  static const IconData checkmark_alt_circle_fill = IconData(0xe184, fontFamily: _bold);
  static const IconData checkmark_circle_fill = IconData(0xe184, fontFamily: _fill);
  static const IconData checkmark_seal = IconData(0xe606, fontFamily: _regular);
  static const IconData checkmark_seal_fill = IconData(0xe606, fontFamily: _fill);
  static const IconData circle = IconData(0xe18a, fontFamily: _regular);
  static const IconData clock = IconData(0xe19a, fontFamily: _regular);
  static const IconData doc_on_doc = IconData(0xe1ca, fontFamily: _regular);
  static const IconData doc_text_fill = IconData(0xe23a, fontFamily: _fill);
  static const IconData ellipsis = IconData(0xe1fe, fontFamily: _bold);
  static const IconData eye = IconData(0xe220, fontFamily: _regular);
  static const IconData eye_fill = IconData(0xe220, fontFamily: _fill);
  static const IconData eye_slash = IconData(0xe224, fontFamily: _regular);
  static const IconData flame = IconData(0xe624, fontFamily: _regular);
  static const IconData gamecontroller = IconData(0xe26e, fontFamily: _regular);
  static const IconData gear_solid = IconData(0xe270, fontFamily: _fill);
  static const IconData gift_fill = IconData(0xe276, fontFamily: _fill);
  static const IconData heart = IconData(0xe2a8, fontFamily: _regular);
  static const IconData heart_fill = IconData(0xe2a8, fontFamily: _fill);
  static const IconData house = IconData(0xe2c2, fontFamily: _regular);
  static const IconData house_fill = IconData(0xe2c2, fontFamily: _fill);
  static const IconData location_fill = IconData(0xeade, fontFamily: _fill);
  static const IconData lock_fill = IconData(0xe2fa, fontFamily: _fill);
  static const IconData map = IconData(0xe31a, fontFamily: _regular);
  static const IconData map_fill = IconData(0xe31a, fontFamily: _fill);
  static const IconData map_pin_ellipse = IconData(0xe316, fontFamily: _regular);
  static const IconData minus = IconData(0xe32a, fontFamily: _bold);
  static const IconData minus_circle_fill = IconData(0xe32c, fontFamily: _fill);
  static const IconData moon_stars = IconData(0xe58e, fontFamily: _regular);
  static const IconData music_note_2 = IconData(0xe340, fontFamily: _regular);
  static const IconData pencil = IconData(0xe3b4, fontFamily: _regular);
  static const IconData person_2 = IconData(0xe4d6, fontFamily: _regular);
  static const IconData person_2_fill = IconData(0xe4d6, fontFamily: _fill);
  static const IconData person_3_fill = IconData(0xe68e, fontFamily: _fill);
  static const IconData person_add = IconData(0xe4d0, fontFamily: _regular);
  static const IconData person_badge_plus_fill = IconData(0xe4d0, fontFamily: _fill);
  static const IconData person_crop_circle = IconData(0xe4c4, fontFamily: _regular);
  static const IconData person_crop_circle_fill = IconData(0xe4c4, fontFamily: _fill);
  static const IconData phone_fill = IconData(0xe3b8, fontFamily: _fill);
  static const IconData photo = IconData(0xe2ca, fontFamily: _regular);
  static const IconData play_circle_fill = IconData(0xe3d2, fontFamily: _fill);
  static const IconData play_fill = IconData(0xe3d0, fontFamily: _fill);
  static const IconData play_rectangle = IconData(0xe8c2, fontFamily: _regular);
  static const IconData plus = IconData(0xe3d4, fontFamily: _bold);
  static const IconData qrcode_viewfinder = IconData(0xebb6, fontFamily: _regular);
  static const IconData question_circle_fill = IconData(0xe3e8, fontFamily: _fill);
  static const IconData rosette = IconData(0xe320, fontFamily: _fill);
  static const IconData scope = IconData(0xe1d6, fontFamily: _regular);
  static const IconData search = IconData(0xe30c, fontFamily: _regular);
  static const IconData smiley = IconData(0xe436, fontFamily: _regular);
  static const IconData sparkles = IconData(0xe6a2, fontFamily: _fill);
  static const IconData sportscourt = IconData(0xe716, fontFamily: _regular);
  static const IconData square_pencil = IconData(0xe34c, fontFamily: _regular);
  static const IconData square_pencil_fill = IconData(0xe34c, fontFamily: _fill);
  static const IconData star = IconData(0xe46a, fontFamily: _regular);
  static const IconData star_circle_fill = IconData(0xe46a, fontFamily: _bold);
  static const IconData star_fill = IconData(0xe46a, fontFamily: _fill);
  static const IconData tag_fill = IconData(0xe478, fontFamily: _fill);
  static const IconData ticket = IconData(0xe490, fontFamily: _regular);
  static const IconData ticket_fill = IconData(0xe490, fontFamily: _fill);
  static const IconData trash = IconData(0xe4a6, fontFamily: _regular);
  static const IconData tree = IconData(0xe6da, fontFamily: _regular);
  static const IconData tv = IconData(0xe754, fontFamily: _regular);
  static const IconData videocam = IconData(0xe4da, fontFamily: _regular);
  static const IconData wifi = IconData(0xe4ea, fontFamily: _regular);
  static const IconData xmark = IconData(0xe4f6, fontFamily: _bold);
}
