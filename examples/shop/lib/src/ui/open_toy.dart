import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';

/// Opens toy [id] from the shop front: it plays its move and its product page comes up. Not while
/// another toy's page is open or still closing.
void openToy(BuildContext context, String id) {
  if (context.read<ShopStage>().product.busy) return;
  context.read<ShopController>().openProduct(id);
}
