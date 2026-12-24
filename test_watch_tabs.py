import unittest
from unittest import mock

import watch_tabs


class ActivityBatcherTests(unittest.TestCase):
    def test_records_one_second_samples_and_consolidates_batch(self):
        batcher = watch_tabs.ActivityBatcher(batch_interval=10.0)
        t0 = 1700000000.0

        batcher.record([], wall_time=t0, now_monotonic=100.0, input_active=False)
        batcher.record([("chrome.exe", "PayPal: Wallet")], wall_time=t0 + 1, now_monotonic=101.0, input_active=True)
        batcher.record([("chrome.exe", "PayPal: Wallet")], wall_time=t0 + 2, now_monotonic=102.0, input_active=True)
        batcher.record([], wall_time=t0 + 3, now_monotonic=103.0, input_active=False)

        self.assertFalse(batcher.should_flush(now_monotonic=105.0))
        self.assertTrue(batcher.should_flush(now_monotonic=110.0))

        batch = batcher.flush(now_monotonic=110.0)
        self.assertIsNotNone(batch)
        self.assertEqual(batch["sample_count"], 4)
        self.assertEqual(batch["active_samples"], 2)
        self.assertEqual(batch["idle_samples"], 2)
        self.assertEqual(batch["input_active_samples"], 2)
        self.assertEqual(batch["input_idle_samples"], 2)
        self.assertEqual(batch["hits"], {("chrome.exe", "PayPal: Wallet"): 2})
        self.assertEqual(len(batch["transitions"]), 3)
        self.assertEqual([t[1] for t in batch["transitions"]], ["closed", "opened", "closed"])

        # After flush, batcher is reset
        self.assertFalse(batcher.should_flush(now_monotonic=120.0))
        self.assertIsNone(batcher.flush())

    def test_format_batch_summary_includes_counts_and_tabs(self):
        batcher = watch_tabs.ActivityBatcher(batch_interval=60.0)
        t0 = 1700000000.0
        batcher.record([("msedge.exe", "PayPal Checkout")], wall_time=t0, now_monotonic=1.0, input_active=True)
        batcher.record([("msedge.exe", "PayPal Checkout")], wall_time=t0 + 1, now_monotonic=2.0, input_active=False)
        batch = batcher.flush()

        summary = watch_tabs.format_batch_summary(batch)
        self.assertIn("PayPal Activity Summary", summary)
        self.assertIn("Samples: 2s | Active: 2s | Idle: 0s", summary)
        self.assertIn("Input: Active 1s | Idle 1s", summary)
        self.assertIn("msedge.exe: PayPal Checkout (2s)", summary)
        self.assertIn("State changes (1):", summary)

    def test_main_once_flushes_single_batch_to_telegram(self):
        with (
            mock.patch.object(watch_tabs, "load_telegram", return_value=("tok", "chat")),
            mock.patch.object(watch_tabs, "paypal_hits", return_value=[("chrome.exe", "PayPal")]),
            mock.patch.object(watch_tabs, "send_telegram", return_value=True) as mock_send,
        ):
            watch_tabs.main(["--once"])

        mock_send.assert_called_once()
        token, chat_id, text = mock_send.call_args[0]
        self.assertEqual((token, chat_id), ("tok", "chat"))
        self.assertIn("Samples: 1s | Active: 1s | Idle: 0s", text)
        self.assertIn("chrome.exe: PayPal (1s)", text)


if __name__ == "__main__":
    unittest.main()
