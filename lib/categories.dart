import 'package:flutter/material.dart';

/// A browsable movie category/genre backed by an Internet Archive query.
class MovieCategory {
  final String name;
  final IconData icon;
  final String query; // archive advancedsearch query (movies)
  final bool mature;

  const MovieCategory(this.name, this.icon, this.query, {this.mature = false});
}

/// Full genre/category grid. All queries target downloadable full movies.
const List<MovieCategory> kMovieCategories = [
  MovieCategory('Action', Icons.local_fire_department,
      '(action) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Comedy', Icons.sentiment_very_satisfied,
      '(comedy) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Horror', Icons.coronavirus,
      'collection:(SciFi_Horror OR Horror) AND mediatype:(movies)'),
  MovieCategory('Sci-Fi', Icons.rocket_launch,
      '(science fiction OR sci-fi) AND mediatype:(movies) AND format:(MPEG4)'),
  MovieCategory('Drama', Icons.theater_comedy,
      '(drama) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Romance', Icons.favorite,
      '(romance) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Thriller', Icons.bolt,
      '(thriller OR suspense) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Mystery', Icons.search,
      '(mystery OR detective) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Crime', Icons.gavel,
      '(crime OR gangster) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Film Noir', Icons.nightlight,
      'collection:(Film_Noir) AND mediatype:(movies)'),
  MovieCategory('Western', Icons.landscape,
      '(western) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('War', Icons.military_tech,
      '(war) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Animation', Icons.animation,
      'collection:(animationandcartoons) AND mediatype:(movies)'),
  MovieCategory('Anime', Icons.auto_awesome,
      '(subject:anime OR anime) AND mediatype:(movies) AND format:(MPEG4)'),
  MovieCategory('Family', Icons.family_restroom,
      '(family OR children) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Adventure', Icons.explore,
      '(adventure) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Fantasy', Icons.castle,
      '(fantasy) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Musical', Icons.music_note,
      '(musical OR music) AND collection:(feature_films) AND mediatype:(movies)'),
  MovieCategory('Documentary', Icons.menu_book,
      '(documentary) AND mediatype:(movies) AND format:(MPEG4)'),
  MovieCategory('Martial Arts', Icons.sports_martial_arts,
      '(kung fu OR martial arts) AND mediatype:(movies) AND format:(MPEG4)'),
  MovieCategory('Silent Era', Icons.music_off,
      'collection:(silent_films) AND mediatype:(movies)'),
  MovieCategory('Classic TV', Icons.tv,
      'collection:(classic_tv) AND mediatype:(movies)'),
];
