import 'package:flutter/material.dart';
import '../services/rating_service.dart';

class RatingDialog extends StatefulWidget {
  final String rideId;
  final String fromUserId;
  final String toUserId;
  final String toUserName;

  const RatingDialog({
    super.key,
    required this.rideId,
    required this.fromUserId,
    required this.toUserId,
    required this.toUserName,
  });

  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  int _rating = 0;
  int _hoverRating = 0;
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitRating() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a rating',
          style: TextStyle(
            color: Colors.white, backgroundColor: Colors.red,
          ),
        )),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final intRating = _rating.toInt();  // Convert to int

    final success = await RatingService.submitRating(
      rideId: widget.rideId,
      fromUserId: widget.fromUserId,
      toUserId: widget.toUserId,
      rating: intRating,  // Use intRating
      comment: _commentController.text.trim().isEmpty ? '' : _commentController.text.trim(),    );

    setState(() => _isSubmitting = false);

    if (success && mounted) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Thank you for rating ${widget.toUserName}!'), backgroundColor: Colors.green),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to submit rating'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Rate ${widget.toUserName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          // Stars
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final starValue = index + 1;
              return GestureDetector(
                onTap: () => setState(() => _rating = starValue),
                onTapDown: (_) => setState(() => _hoverRating = starValue),
                onTapCancel: () => setState(() => _hoverRating = 0),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    (starValue <= (_hoverRating > 0 ? _hoverRating : _rating))
                        ? Icons.star
                        : Icons.star_border,
                    size: 30,
                    color: Colors.amber,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          // TextField(
          //   controller: _commentController,
          //   decoration: const InputDecoration(
          //     labelText: 'Leave a comment (optional)',
          //     border: OutlineInputBorder(),
          //   ),
          //   maxLines: 3,
          // ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Skip'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submitRating,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurple,
          ),
          child: _isSubmitting
              ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Text('Submit'),
        ),
      ],
    );
  }
}