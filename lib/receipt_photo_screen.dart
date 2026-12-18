import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'receipts.dart';

class ReceiptPhotoScreen extends StatefulWidget {
  const ReceiptPhotoScreen({
    super.key,
    required this.home,
    required this.receipt,
  });

  final Home home;
  final Receipt receipt;

  @override
  State<ReceiptPhotoScreen> createState() => _ReceiptPhotoScreenState();
}

class _ReceiptPhotoScreenState extends State<ReceiptPhotoScreen> {
  late final _photo = api.download(
    '/homes/${widget.home.id}/receipts/${widget.receipt.id}/photo',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.receipt.product)),
      body: FutureBuilder(
        future: _photo,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(errorText(snapshot.error!)));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          // İki parmakla yakınlaştırılabilir.
          return InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.memory(snapshot.data!)),
          );
        },
      ),
    );
  }
}