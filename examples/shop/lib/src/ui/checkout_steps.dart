import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/cart.dart';
import '../domain/catalogue.dart';
import '../domain/checkout.dart';
import '../motion/checkout_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';
import 'parts/card_preview.dart';
import 'parts/qris_ticket.dart' show CardGlyph, QrisGlyph;
import 'sack_screen.dart' show thumbAsset;
import 'type.dart';

/// What a field asks for: its label, a hint, its keyboard and what it lets through.
typedef FieldSpec = ({
  String label,
  String hint,
  TextInputType keyboard,
  TextCapitalization capitals,
  List<TextInputFormatter> formatters,
  List<String> autofill,
});

final Map<Field, FieldSpec> fieldSpecs = {
  Field.name: (
    label: 'Name',
    hint: 'Who the sack goes to',
    keyboard: TextInputType.name,
    capitals: TextCapitalization.words,
    formatters: const [],
    autofill: const [AutofillHints.name],
  ),
  Field.address: (
    label: 'Street and number',
    hint: '1 Snowdrift Lane',
    keyboard: TextInputType.streetAddress,
    capitals: TextCapitalization.words,
    formatters: const [],
    autofill: const [AutofillHints.streetAddressLine1],
  ),
  Field.town: (
    label: 'Town',
    hint: 'Frostbury',
    keyboard: TextInputType.text,
    capitals: TextCapitalization.words,
    formatters: const [],
    autofill: const [AutofillHints.addressCity],
  ),
  Field.postcode: (
    label: 'Postcode',
    hint: 'FB1 2XM',
    keyboard: TextInputType.text,
    capitals: TextCapitalization.characters,
    formatters: [LengthLimitingTextInputFormatter(10)],
    autofill: const [AutofillHints.postalCode],
  ),
  Field.giftNote: (
    label: 'Gift note',
    hint: 'Merry Christmas! Love from…',
    keyboard: TextInputType.multiline,
    capitals: TextCapitalization.sentences,
    formatters: const [],
    autofill: const [],
  ),
  Field.cardNumber: (
    label: 'Card number',
    hint: cardGroups(testCardNumber),
    keyboard: TextInputType.number,
    capitals: TextCapitalization.none,
    formatters: [CardNumberFormatter()],
    autofill: const [AutofillHints.creditCardNumber],
  ),
  Field.cardName: (
    label: 'Name on the card',
    hint: 'As it is on the card',
    keyboard: TextInputType.name,
    capitals: TextCapitalization.characters,
    formatters: const [],
    autofill: const [AutofillHints.creditCardName],
  ),
  Field.expiry: (
    label: 'Expiry',
    hint: 'MM/YY',
    keyboard: TextInputType.number,
    capitals: TextCapitalization.none,
    formatters: [ExpiryFormatter()],
    autofill: const [AutofillHints.creditCardExpirationDate],
  ),
  Field.cvv: (
    label: 'CVV',
    hint: '123',
    keyboard: TextInputType.number,
    capitals: TextCapitalization.none,
    formatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ],
    autofill: const [AutofillHints.creditCardSecurityCode],
  ),
};

/// Keeps a card number's digits, at most 16, in groups of four.
class CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = digitsOf(newValue.text);
    final text = cardGroups(
      digits.length > 16 ? digits.substring(0, 16) : digits,
    );
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Keeps an expiry's four digits as MM/YY.
class ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = digitsOf(newValue.text);
    if (digits.length > 4) digits = digits.substring(0, 4);
    final text = digits.length > 2
        ? '${digits.substring(0, 2)}/${digits.substring(2)}'
        : digits;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// One of the form's fields: a Material text field that shakes on its own node when its problem
/// shows. A line under it is kept for the problem, so a problem showing moves nothing below.
class CheckoutField extends StatelessWidget {
  final Field field;
  final GerakNode node;
  final TextEditingController controller;
  final String? problem;
  final FocusNode? focus;
  final TextInputAction action;
  final ValueChanged<String> onChanged;

  const CheckoutField({
    super.key,
    required this.field,
    required this.node,
    required this.controller,
    required this.problem,
    required this.onChanged,
    this.focus,
    this.action = TextInputAction.next,
  });

  @override
  Widget build(BuildContext context) {
    final spec = fieldSpecs[field]!;
    final note = field == Field.giftNote;
    final theme = Theme.of(context);
    final looks = theme.inputDecorationTheme;
    final wrong = problem != null;
    final red = TextStyle(color: theme.colorScheme.error);
    // The label always sits on the box's top edge (the theme's floating label behaviour), so the
    // gap keeps it clear of the helper line of the field above.
    return Padding(
      padding: const EdgeInsets.only(bottom: _fieldGap),
      child: Moved(
        node: node,
        child: TextField(
          key: ValueKey<String>('field ${field.name}'),
          controller: controller,
          focusNode: focus,
          // The problem is the helper line, in red, which shows at once. As Material's error line
          // it would fade and slide in by itself, apart from the field's shake.
          decoration: InputDecoration(
            labelText: spec.label,
            hintText: spec.hint,
            helperText: problem ?? (note ? null : ' '),
            helperStyle: wrong ? looks.errorStyle : null,
            helperMaxLines: 1,
            labelStyle: wrong ? red : null,
            floatingLabelStyle: wrong ? red : null,
            enabledBorder: wrong ? looks.errorBorder : null,
            focusedBorder: wrong ? looks.focusedErrorBorder : null,
          ),
          keyboardType: spec.keyboard,
          textInputAction: note ? TextInputAction.newline : action,
          textCapitalization: spec.capitals,
          inputFormatters: spec.formatters,
          autofillHints: spec.autofill,
          minLines: 1,
          maxLines: note ? 2 : 1,
          maxLength: note ? giftNoteLength : null,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// The room below a field, between its helper line and the next field's label.
const _fieldGap = 6.0;

/// Two short fields side by side, such as town and postcode, or one under the other where the
/// step is narrower than [sideBySide]: there half the width cuts their problem lines short.
class FieldPair extends StatelessWidget {
  final Widget first;
  final Widget second;

  const FieldPair({super.key, required this.first, required this.second});

  /// The narrowest step that keeps the two side by side: each half then has room for the
  /// longest problem line ("This card has expired").
  static const sideBySide = 340.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < sideBySide
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, second],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ),
  );
}

/// A heading in a step.
class _Heading extends StatelessWidget {
  final String text;
  final ShopLook look;
  final Widget? action;

  const _Heading(this.text, {required this.look, this.action});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Label(text, colour: look.ink, header: true),
        const Spacer(),
        ?action,
      ],
    ),
  );
}

/// The first step: where the sack goes, gift wrap, and how it travels.
class DeliveryStep extends StatelessWidget {
  final CheckoutStage stage;
  final Checkout checkout;
  final Map<Field, TextEditingController> text;
  final ShopController shop;
  final ShopLook look;

  const DeliveryStep({
    super.key,
    required this.stage,
    required this.checkout,
    required this.text,
    required this.shop,
    required this.look,
  });

  Widget _field(Field field, {TextInputAction action = TextInputAction.next}) =>
      CheckoutField(
        field: field,
        node: stage.fields[field.index],
        controller: text[field]!,
        problem: checkout.problems[field],
        action: action,
        onChanged: (value) => shop.fill(field, value),
      );

  @override
  Widget build(BuildContext context) {
    final form = checkout.form;
    // A scroll view over a column, not a ListView: a list paints only what is in view, so the
    // choices, pushed out of view by the gift note, would vanish instead of gliding out.
    return SingleChildScrollView(
      key: const PageStorageKey<String>('delivery'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading('Where it goes', look: look),
          _field(Field.name),
          _field(Field.address),
          FieldPair(
            first: _field(Field.town),
            second: _field(Field.postcode, action: TextInputAction.done),
          ),
          const SizedBox(height: 4),
          Material(
            color: look.card,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: look.line),
            ),
            child: SwitchListTile(
              key: const ValueKey<String>('gift wrap'),
              value: form.giftWrap,
              onChanged: (on) => stage.giftNote(
                on: on,
                change: () => shop.giftWrap(on: on),
              ),
              title: Text(
                'Gift wrap',
                style: TextStyle(fontWeight: FontWeight.w800, color: look.ink),
              ),
              subtitle: Text(
                'Red paper and a gold bow · +${formatPrice(giftWrapPrice)}',
                style: TextStyle(color: look.dim),
              ),
            ),
          ),
          if (form.giftWrap)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Moved(
                node: stage.note,
                selfFade: true,
                child: AsPicture(
                  node: stage.note,
                  child: _field(Field.giftNote),
                ),
              ),
            ),
          const SizedBox(height: 20),
          _Heading('How it travels', look: look),
          DeliveryChoice(
            stage: stage,
            chosen: form.delivery,
            look: look,
            onChoose: (delivery) {
              shop.chooseDelivery(delivery);
              stage.pickDelivery(delivery.index);
            },
          ),
        ],
      ),
    );
  }
}

/// How tall a delivery's choice is, and the gap between two.
const choiceHeight = 68.0;
const choiceGap = 10.0;

/// The two ways the sack can travel, and a red outline round the chosen one that springs to it
/// (`delivery pick`, placed by the choices' own places).
class DeliveryChoice extends StatefulWidget {
  final CheckoutStage stage;
  final Delivery chosen;
  final ShopLook look;
  final ValueChanged<Delivery> onChoose;

  const DeliveryChoice({
    super.key,
    required this.stage,
    required this.chosen,
    required this.look,
    required this.onChoose,
  });

  @override
  State<DeliveryChoice> createState() => _DeliveryChoiceState();
}

class _DeliveryChoiceState extends State<DeliveryChoice> {
  @override
  void initState() {
    super.initState();
    // The outline starts round the choice made before, once the choices are laid out.
    if (widget.chosen.index != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.stage.pickDelivery(widget.chosen.index, jump: true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return Moved(
      node: widget.stage.delivery,
      child: Stack(
        children: [
          Column(
            children: [
              for (final delivery in Delivery.values)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: delivery == Delivery.values.last ? 0 : choiceGap,
                  ),
                  child: Moved(
                    node: widget.stage.choices[delivery.index],
                    child: _Choice(
                      delivery: delivery,
                      chosen: delivery == widget.chosen,
                      look: look,
                      onTap: () => widget.onChoose(delivery),
                    ),
                  ),
                ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: choiceHeight,
            child: IgnorePointer(
              child: Moved(
                node: widget.stage.pick,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: look.accent.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: look.accent, width: 2),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final Delivery delivery;
  final bool chosen;
  final ShopLook look;
  final VoidCallback onTap;

  const _Choice({
    required this.delivery,
    required this.chosen,
    required this.look,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: choiceHeight,
    child: Material(
      color: look.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: look.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: chosen,
        child: InkWell(
          key: ValueKey<String>('delivery ${delivery.name}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                // A radio dot, filled for the chosen one.
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: chosen ? look.accent : look.dim,
                      width: 2,
                    ),
                  ),
                  child: chosen
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: look.accent,
                          ),
                          child: const SizedBox.square(dimension: 10),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        delivery.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: look.ink,
                        ),
                      ),
                      Text(
                        delivery.when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: look.dim),
                      ),
                    ],
                  ),
                ),
                Text(
                  delivery.price == 0 ? 'Free' : formatPrice(delivery.price),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: look.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// How tall a way to pay's choice is.
const payChoiceHeight = 64.0;

/// The two ways to pay side by side, and a red outline round the chosen one that springs sideways
/// to it (`pay pick`, placed by the choices' own places).
class PayChoice extends StatefulWidget {
  final CheckoutStage stage;
  final PayBy chosen;
  final ShopLook look;
  final ValueChanged<PayBy> onChoose;

  const PayChoice({
    super.key,
    required this.stage,
    required this.chosen,
    required this.look,
    required this.onChoose,
  });

  @override
  State<PayChoice> createState() => _PayChoiceState();
}

class _PayChoiceState extends State<PayChoice> {
  @override
  void initState() {
    super.initState();
    // The outline starts round the way chosen before, once the choices are laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.stage.pickPay(widget.chosen.index, jump: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - choiceGap) / 2;
        return Moved(
          node: widget.stage.pay,
          child: Stack(
            children: [
              Row(
                children: [
                  for (final payBy in PayBy.values) ...[
                    if (payBy.index > 0) const SizedBox(width: choiceGap),
                    SizedBox(
                      width: width,
                      child: Moved(
                        node: widget.stage.payChoices[payBy.index],
                        child: _PayTile(
                          payBy: payBy,
                          chosen: payBy == widget.chosen,
                          look: look,
                          onTap: () => widget.onChoose(payBy),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Positioned(
                left: 0,
                top: 0,
                width: width,
                height: payChoiceHeight,
                child: IgnorePointer(
                  child: Moved(
                    node: widget.stage.payPick,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: look.accent.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: look.accent, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PayTile extends StatelessWidget {
  final PayBy payBy;
  final bool chosen;
  final ShopLook look;
  final VoidCallback onTap;

  const _PayTile({
    required this.payBy,
    required this.chosen,
    required this.look,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final glyph = chosen ? look.accent : look.dim;
    return SizedBox(
      height: payChoiceHeight,
      child: Material(
        color: look.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: look.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: chosen,
          child: InkWell(
            key: ValueKey<String>('pay ${payBy.name}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 22,
                    child: CustomPaint(
                      painter: switch (payBy) {
                        PayBy.card => CardGlyph(color: glyph),
                        PayBy.qris => QrisGlyph(color: glyph),
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          payBy.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: look.ink,
                          ),
                        ),
                        Text(
                          payBy.detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: look.dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the payment step says when QRIS pays: what it is, and that its code comes with the order.
class _QrisNote extends StatelessWidget {
  final ShopLook look;

  const _QrisNote({required this.look});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: look.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: look.line),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 34,
                child: CustomPaint(painter: QrisGlyph(color: look.accent)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Scan to pay with QRIS',
                  style: nameStyle(look.ink, size: 17),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Any bank or e-wallet app that takes QRIS pays it. Its code shows once you place the '
            'order, and lasts 15 minutes.',
            style: TextStyle(fontSize: 14, height: 1.35, color: look.ink),
          ),
          const SizedBox(height: 10),
          Text(
            'No money moves: this shop only pretends.',
            style: TextStyle(fontSize: 12, color: look.dim),
          ),
        ],
      ),
    ),
  );
}

/// The second step: how to pay. By card, the card turns over for its CVV; by QRIS, a note says its
/// code comes with the order.
class PaymentStep extends StatelessWidget {
  final CheckoutStage stage;
  final Checkout checkout;
  final Map<Field, TextEditingController> text;
  final FocusNode cvv;
  final ShopController shop;
  final ShopLook look;

  const PaymentStep({
    super.key,
    required this.stage,
    required this.checkout,
    required this.text,
    required this.cvv,
    required this.shop,
    required this.look,
  });

  Widget _field(
    Field field, {
    TextInputAction action = TextInputAction.next,
    FocusNode? focus,
  }) => CheckoutField(
    field: field,
    node: stage.fields[field.index],
    controller: text[field]!,
    problem: checkout.problems[field],
    action: action,
    focus: focus,
    onChanged: (value) => shop.fill(field, value),
  );

  @override
  Widget build(BuildContext context) {
    final form = checkout.form;
    return ListView(
      key: const PageStorageKey<String>('payment'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        PayChoice(
          stage: stage,
          chosen: form.payBy,
          look: look,
          onChoose: shop.payBy,
        ),
        const SizedBox(height: 20),
        Moved(
          node: stage.payBody,
          child: switch (form.payBy) {
            PayBy.card => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Moved(
                    node: stage.card,
                    child: CardPreview(
                      front: stage.front,
                      back: stage.rear,
                      number: form[Field.cardNumber],
                      name: form[Field.cardName],
                      expiry: form[Field.expiry],
                      cvv: form[Field.cvv],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _field(Field.cardNumber),
                FieldPair(
                  first: _field(Field.expiry),
                  second: _field(Field.cvv, focus: cvv),
                ),
                _field(Field.cardName, action: TextInputAction.done),
                Text(
                  'No card is charged: this shop only pretends. Try ${cardGroups(testCardNumber)}.',
                  style: TextStyle(fontSize: 12, color: look.dim),
                ),
              ],
            ),
            PayBy.qris => _QrisNote(look: look),
          },
        ),
      ],
    );
  }
}

/// The last step: everything at a glance before the order is placed.
class ReviewStep extends StatelessWidget {
  final Checkout checkout;
  final Cart cart;
  final ShopController shop;
  final ShopLook look;

  const ReviewStep({
    super.key,
    required this.checkout,
    required this.cart,
    required this.shop,
    required this.look,
  });

  @override
  Widget build(BuildContext context) {
    final form = checkout.form;
    final digits = digitsOf(form[Field.cardNumber]);
    final note = form[Field.giftNote].trim();
    TextStyle body([Color? colour]) =>
        TextStyle(fontSize: 14, height: 1.35, color: colour ?? look.ink);
    Widget change(CheckoutStep step, String what) => TextButton(
      key: ValueKey<String>('change ${step.name}'),
      onPressed: () => shop.chooseStep(step),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        foregroundColor: look.accent,
      ),
      child: Text('Change', semanticsLabel: 'Change the $what'),
    );
    Widget section(String title, List<Widget> lines, {Widget? action}) =>
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
          decoration: BoxDecoration(
            color: look.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: look.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Heading(title, look: look, action: action),
              ...lines,
            ],
          ),
        );
    Widget sum(String label, int amount, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: strong ? nameStyle(look.ink, size: 19) : body(look.dim),
          ),
          const Spacer(),
          Text(
            amount == 0 && !strong ? 'Free' : formatPrice(amount),
            style: strong ? moneyStyle(look.ink, size: 19) : body(),
          ),
        ],
      ),
    );
    return ListView(
      key: const PageStorageKey<String>('review'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        section('Your toys', [
          for (final line in cart.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      thumbAsset(line.toyId, line.colourway),
                      width: 40,
                      height: 40,
                      cacheWidth: (40 * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                      cacheHeight: (40 * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: look.chip,
                        child: const SizedBox.square(dimension: 40),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: line.toy.name,
                        style: nameStyle(look.ink, size: 15),
                        children: [
                          TextSpan(
                            text: ' × ${line.quantity}',
                            style: body(look.dim),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    formatPrice(line.total),
                    style: moneyStyle(look.ink, size: 15),
                  ),
                ],
              ),
            ),
        ]),
        section('Deliver to', [
          Text(form[Field.name], style: body()),
          Text(form[Field.address], style: body()),
          Text('${form[Field.town]} ${form[Field.postcode]}', style: body()),
          const SizedBox(height: 4),
          Text(
            '${form.delivery.title} · ${form.delivery.when}',
            style: body(look.dim),
          ),
          Text(
            form.giftWrap
                ? (note.isEmpty
                      ? 'Gift wrapped'
                      : 'Gift wrapped, with a note: “$note”')
                : 'Not gift wrapped',
            style: body(look.dim),
          ),
        ], action: change(CheckoutStep.delivery, 'delivery')),
        section('Pay with', [
          Text(switch (form.payBy) {
            PayBy.card =>
              'Card ending ${digits.length >= 4 ? digits.substring(digits.length - 4) : '····'}'
                  ' · ${form[Field.expiry]}',
            PayBy.qris => 'QRIS, scanned once you place the order',
          }, style: body()),
        ], action: change(CheckoutStep.payment, 'card')),
        sum('Toys', cart.subtotal),
        sum('Delivery', form.delivery.price),
        if (form.giftWrap) sum('Gift wrap', giftWrapPrice),
        const Divider(height: 18),
        sum('Total', totalOf(cart, form), strong: true),
      ],
    );
  }
}
