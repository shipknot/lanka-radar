import 'package:flutter/widgets.dart';
import 'package:lanka_radar/app/icons.dart';

/// The icons of a place, by the name it was given: filled for the middle of the
/// radar, in two tones for its row.
typedef PlaceLook = ({IconData filled, TwoTone tones});

PlaceLook placeLook(String name) => switch (name.trim().toLowerCase()) {
  'home' || 'house' => (filled: AppIcons.homePlace, tones: AppIcons.home),
  'work' || 'office' => (filled: AppIcons.workPlace, tones: AppIcons.jobs),
  'school' => (filled: AppIcons.schoolPlace, tones: AppIcons.exams),
  'family' => (filled: AppIcons.familyPlace, tones: AppIcons.family),
  _ => (filled: AppIcons.otherPlace, tones: AppIcons.mapPin),
};
