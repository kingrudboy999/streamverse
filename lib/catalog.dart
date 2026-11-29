/// Browse rows shown on the home screen. Each maps to an Internet Archive
/// collection or query. All are verified to return public-domain titles.
class BrowseCategory {
  final String title;
  final String query;
  final String sort;

  const BrowseCategory(this.title, this.query, {this.sort = 'downloads desc'});
}

const List<BrowseCategory> kCategories = [
  BrowseCategory(
      'Trending Movies', 'collection:(feature_films) AND mediatype:(movies)'),
  BrowseCategory(
      'Classic TV Shows', 'collection:(classic_tv) AND mediatype:(movies)'),
  BrowseCategory(
      'Sci-Fi & Horror', 'collection:(SciFi_Horror) AND mediatype:(movies)'),
  BrowseCategory(
      'Film Noir', 'collection:(Film_Noir) AND mediatype:(movies)'),
  BrowseCategory('Cartoons & Animation',
      'collection:(animationandcartoons) AND mediatype:(movies)'),
  BrowseCategory(
      'Westerns', '(western) AND collection:(feature_films)'),
  BrowseCategory(
      'Comedy Classics', '(comedy) AND collection:(feature_films)'),
  BrowseCategory(
      'Silent Era', 'collection:(silent_films) AND mediatype:(movies)'),
];
