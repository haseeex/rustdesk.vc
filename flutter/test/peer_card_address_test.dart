import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/peer_card.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Binding extends Fake implements RustdeskImpl {
  @override
  String translate(
          {required String name, required String locale, dynamic hint}) =>
      name;

  @override
  String getLocalFlutterOption({required String k, dynamic hint}) => '';

  @override
  Future<void> setLocalFlutterOption(
      {required String k, required String v, dynamic hint}) async {}

  @override
  bool isOutgoingOnly({dynamic hint}) => false;

  @override
  bool isDisableAb({dynamic hint}) => true;

  @override
  bool isDisableAccount({dynamic hint}) => false;

  @override
  bool isDisableGroupPanel({dynamic hint}) => true;

  @override
  bool mainIsOptionFixed({required String key, dynamic hint}) => false;

  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';

  @override
  String mainGetBuildinOption({required String key, dynamic hint}) => '';

  @override
  Future<String> mainGetLastRemoteId({dynamic hint}) async => '';

  @override
  Future<void> mainLoadRecentPeers({dynamic hint}) async {}

  @override
  Future<void> mainLoadLanPeers({dynamic hint}) async {}
}

Peer _peer(Map<String, dynamic> json) => Peer.fromJson({
      'username': 'vanca',
      'hostname': 'gem12-pro',
      'platform': 'Windows',
      'alias': '',
      'tags': [],
      ...json,
    });

void main() {
  setUpAll(() async {
    isTest = true;
    platformFFI.setBindingForTesting(_Binding());
    await initGlobalFFI();
  });

  Future<void> pumpCard(
      WidgetTester tester, Peer peer, PeerUiType uiType) async {
    peerCardUiType.value = uiType;
    await tester.pumpWidget(MaterialApp(
      home: ChangeNotifierProvider.value(
        value: gFFI.peerTabModel,
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 500,
              height: uiType == PeerUiType.grid ? 140 : 60,
              child: RecentPeerCard(peer: peer, menuPadding: null),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('list card shows peer id as connection address', (tester) async {
    final peer = _peer({
      'id': '1618946036',
      'alias': 'Gem12 Pro 服务器',
    });
    await pumpCard(tester, peer, PeerUiType.list);
    expect(find.text('Gem12 Pro 服务器'), findsOneWidget);
    expect(find.text('1618946036 · vanca@gem12-pro'), findsOneWidget);
  });

  testWidgets('list card shows direct ip address for a peer added by address',
      (tester) async {
    final peer = _peer({
      'id': '10.126.126.1:31287',
      'alias': '安徽今朝时代 OCV',
      'username': 'Administrator',
      'hostname': 'win-nhe8fv1imqf',
    });
    await pumpCard(tester, peer, PeerUiType.list);
    expect(find.text('安徽今朝时代 OCV'), findsOneWidget);
    expect(
        find.text('10.126.126.1:31287 · Administrator@win-nhe8fv1imqf'),
        findsOneWidget);
  });

  testWidgets('grid card shows connection address', (tester) async {
    final peer = _peer({
      'id': '1618946036',
      'alias': 'Gem12 Pro 服务器',
    });
    await pumpCard(tester, peer, PeerUiType.grid);
    expect(find.text('1618946036 · vanca@gem12-pro'), findsOneWidget);
  });

  testWidgets('card without alias does not repeat the peer id', (tester) async {
    final peer = _peer({'id': '1618946036'});
    await pumpCard(tester, peer, PeerUiType.list);
    expect(find.text('1 618 946 036'), findsOneWidget);
    expect(find.text('vanca@gem12-pro'), findsOneWidget);
    expect(find.textContaining('·'), findsNothing);
  });
}
