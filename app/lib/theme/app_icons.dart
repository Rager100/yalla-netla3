// ignore_for_file: constant_identifier_names
import 'package:flutter/cupertino.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Every icon the app draws itself, in one place. The names match the
/// CupertinoIcons they replaced, so a screen reads `AppIcons.heart_fill`.
/// Phosphor (MIT): rounded, even strokes and real fill variants, close to the
/// current iPhone symbols. The tab bar and the settings rows still use the
/// system's own SF Symbols on iOS (see TileIcon); the chevrons stay
/// CupertinoIcons because they flip for right-to-left.
class AppIcons {
  AppIcons._();

  // chevrons: direction-aware system glyphs
  static const IconData chevron_forward = CupertinoIcons.chevron_forward;
  static const IconData chevron_right = CupertinoIcons.chevron_right;
  static const IconData chevron_left = CupertinoIcons.chevron_left;
  static const IconData right_chevron = CupertinoIcons.right_chevron;
  static const IconData left_chevron = CupertinoIcons.left_chevron;

  static const IconData arrow_turn_up_right = PhosphorIconsBold.arrowBendUpRight;
  static const IconData arrow_up = PhosphorIconsBold.arrowUp;
  static const IconData battery_charging = PhosphorIconsRegular.batteryCharging;
  static const IconData bell_fill = PhosphorIconsFill.bell;
  static const IconData bolt_fill = PhosphorIconsFill.lightning;
  static const IconData bookmark = PhosphorIconsRegular.bookmarkSimple;
  static const IconData building_2_fill = PhosphorIconsFill.buildings;
  static const IconData calendar = PhosphorIconsRegular.calendarBlank;
  static const IconData calendar_badge_plus = PhosphorIconsRegular.calendarPlus;
  static const IconData camera = PhosphorIconsRegular.camera;
  static const IconData car_fill = PhosphorIconsFill.car;
  static const IconData chart_bar_alt_fill = PhosphorIconsFill.chartBar;
  static const IconData chat_bubble_fill = PhosphorIconsFill.chatCircle;
  static const IconData chat_bubble_text_fill = PhosphorIconsFill.chatText;
  static const IconData checkmark_alt = PhosphorIconsBold.check;
  static const IconData checkmark_alt_circle_fill = PhosphorIconsBold.checkCircle;
  static const IconData checkmark_circle_fill = PhosphorIconsFill.checkCircle;
  static const IconData checkmark_seal = PhosphorIconsRegular.sealCheck;
  static const IconData checkmark_seal_fill = PhosphorIconsFill.sealCheck;
  static const IconData circle = PhosphorIconsRegular.circle;
  static const IconData clock = PhosphorIconsRegular.clock;
  static const IconData doc_on_doc = PhosphorIconsRegular.copy;
  static const IconData doc_text_fill = PhosphorIconsFill.fileText;
  static const IconData ellipsis = PhosphorIconsBold.dotsThree;
  static const IconData eye = PhosphorIconsRegular.eye;
  static const IconData eye_fill = PhosphorIconsFill.eye;
  static const IconData eye_slash = PhosphorIconsRegular.eyeSlash;
  static const IconData flame = PhosphorIconsRegular.flame;
  static const IconData gamecontroller = PhosphorIconsRegular.gameController;
  static const IconData gear_solid = PhosphorIconsFill.gear;
  static const IconData gift_fill = PhosphorIconsFill.gift;
  static const IconData heart = PhosphorIconsRegular.heart;
  static const IconData heart_fill = PhosphorIconsFill.heart;
  static const IconData house = PhosphorIconsRegular.house;
  static const IconData house_fill = PhosphorIconsFill.house;
  static const IconData location_fill = PhosphorIconsFill.navigationArrow;
  static const IconData lock_fill = PhosphorIconsFill.lock;
  static const IconData map = PhosphorIconsRegular.mapTrifold;
  static const IconData map_fill = PhosphorIconsFill.mapTrifold;
  static const IconData map_pin_ellipse = PhosphorIconsRegular.mapPin;
  static const IconData minus = PhosphorIconsBold.minus;
  static const IconData minus_circle_fill = PhosphorIconsFill.minusCircle;
  static const IconData moon_stars = PhosphorIconsRegular.moonStars;
  static const IconData music_note_2 = PhosphorIconsRegular.musicNotes;
  static const IconData pencil = PhosphorIconsRegular.pencilSimple;
  static const IconData person_2 = PhosphorIconsRegular.users;
  static const IconData person_2_fill = PhosphorIconsFill.users;
  static const IconData person_3_fill = PhosphorIconsFill.usersThree;
  static const IconData person_add = PhosphorIconsRegular.userPlus;
  static const IconData person_badge_plus_fill = PhosphorIconsFill.userPlus;
  static const IconData person_crop_circle = PhosphorIconsRegular.userCircle;
  static const IconData person_crop_circle_fill = PhosphorIconsFill.userCircle;
  static const IconData phone_fill = PhosphorIconsFill.phone;
  static const IconData photo = PhosphorIconsRegular.image;
  static const IconData play_circle_fill = PhosphorIconsFill.playCircle;
  static const IconData play_fill = PhosphorIconsFill.play;
  static const IconData play_rectangle = PhosphorIconsRegular.filmSlate;
  static const IconData plus = PhosphorIconsBold.plus;
  static const IconData qrcode_viewfinder = PhosphorIconsRegular.scan;
  static const IconData question_circle_fill = PhosphorIconsFill.question;
  static const IconData rosette = PhosphorIconsFill.medal;
  static const IconData scope = PhosphorIconsRegular.crosshair;
  static const IconData search = PhosphorIconsRegular.magnifyingGlass;
  static const IconData smiley = PhosphorIconsRegular.smiley;
  static const IconData sparkles = PhosphorIconsFill.sparkle;
  static const IconData sportscourt = PhosphorIconsRegular.soccerBall;
  static const IconData square_pencil = PhosphorIconsRegular.notePencil;
  static const IconData square_pencil_fill = PhosphorIconsFill.notePencil;
  static const IconData star = PhosphorIconsRegular.star;
  static const IconData star_circle_fill = PhosphorIconsBold.star;
  static const IconData star_fill = PhosphorIconsFill.star;
  static const IconData tag_fill = PhosphorIconsFill.tag;
  static const IconData ticket = PhosphorIconsRegular.ticket;
  static const IconData ticket_fill = PhosphorIconsFill.ticket;
  static const IconData trash = PhosphorIconsRegular.trash;
  static const IconData tree = PhosphorIconsRegular.tree;
  static const IconData tv = PhosphorIconsRegular.television;
  static const IconData videocam = PhosphorIconsRegular.videoCamera;
  static const IconData wifi = PhosphorIconsRegular.wifiHigh;
  static const IconData xmark = PhosphorIconsBold.x;
}
