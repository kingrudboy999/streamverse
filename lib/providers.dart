/// Provider registry — the "provider management system".
///
/// Every source the app talks to is described here with its capabilities. The
/// home screen and Providers screen read this list, so connecting a new
/// *legitimate* source is: (1) add an adapter service (like ArchiveService /
/// WikimediaService), (2) register a [MediaProvider] entry here, (3) surface its
/// rows. Playable providers feed the "Available Now" catalogue; metadata
/// providers feed "Discover" only.
enum ProviderKind { playable, metadata }

class MediaProvider {
  final String id;
  final String name;
  final String description;
  final ProviderKind kind;
  final bool canStream;
  final bool canDownload;
  final bool enabled;
  final String licensing;

  const MediaProvider({
    required this.id,
    required this.name,
    required this.description,
    required this.kind,
    required this.canStream,
    required this.canDownload,
    required this.enabled,
    required this.licensing,
  });

  bool get isPlayable => kind == ProviderKind.playable;
}

const List<MediaProvider> kProviders = [
  MediaProvider(
    id: 'archive',
    name: 'Internet Archive',
    description: 'Public-domain & openly-licensed movies and classic TV with real video files.',
    kind: ProviderKind.playable,
    canStream: true,
    canDownload: true,
    enabled: true,
    licensing: 'Public domain / open licenses',
  ),
  MediaProvider(
    id: 'wikimedia',
    name: 'Wikimedia Commons',
    description: 'Freely-licensed films and videos (CC0 / CC BY / CC BY-SA / PD) with attribution.',
    kind: ProviderKind.playable,
    canStream: true,
    canDownload: true,
    enabled: true,
    licensing: 'Creative Commons / Public domain',
  ),
  MediaProvider(
    id: 'library',
    name: 'My Library',
    description: 'Your own uploaded or licensed content, hosted in Supabase storage.',
    kind: ProviderKind.playable,
    canStream: true,
    canDownload: true,
    enabled: true,
    licensing: 'Owner-provided / licensed',
  ),
  MediaProvider(
    id: 'tvmaze',
    name: 'TVmaze',
    description: 'TV show info, cast, seasons, episodes, ratings, schedule. Metadata only — no video.',
    kind: ProviderKind.metadata,
    canStream: false,
    canDownload: false,
    enabled: true,
    licensing: 'CC BY-SA (data)',
  ),
  MediaProvider(
    id: 'itunes',
    name: 'Apple iTunes',
    description: 'Current/recent movies: posters, trailers and legal "where to watch" links.',
    kind: ProviderKind.metadata,
    canStream: false,
    canDownload: false,
    enabled: true,
    licensing: 'Apple feeds (metadata/links)',
  ),
];

List<MediaProvider> get playableProviders =>
    kProviders.where((p) => p.enabled && p.isPlayable).toList();
List<MediaProvider> get metadataProviders =>
    kProviders.where((p) => p.enabled && !p.isPlayable).toList();
