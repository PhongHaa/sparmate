//! Xếp hạng Elo cho võ sĩ. Dùng để gợi ý đối thủ cân sức.

const K_FACTOR: f64 = 32.0;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Outcome {
    AWins,
    BWins,
    Draw,
}

/// Xác suất thắng kỳ vọng của A trước B.
fn expected(rating_a: i32, rating_b: i32) -> f64 {
    1.0 / (1.0 + 10f64.powf((rating_b - rating_a) as f64 / 400.0))
}

/// Trả về (elo mới của A, elo mới của B).
pub fn update(rating_a: i32, rating_b: i32, outcome: Outcome) -> (i32, i32) {
    let score_a = match outcome {
        Outcome::AWins => 1.0,
        Outcome::BWins => 0.0,
        Outcome::Draw => 0.5,
    };
    let delta = (K_FACTOR * (score_a - expected(rating_a, rating_b))).round() as i32;
    // Tổng điểm được bảo toàn
    (rating_a + delta, rating_b - delta)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn equal_ratings_winner_gains_16() {
        assert_eq!(update(1200, 1200, Outcome::AWins), (1216, 1184));
        assert_eq!(update(1200, 1200, Outcome::BWins), (1184, 1216));
    }

    #[test]
    fn draw_between_equals_changes_nothing() {
        assert_eq!(update(1500, 1500, Outcome::Draw), (1500, 1500));
    }

    #[test]
    fn upset_win_gains_more() {
        let (underdog, _) = update(1000, 1400, Outcome::AWins);
        let (favourite, _) = update(1400, 1000, Outcome::AWins);
        assert!(underdog - 1000 > favourite - 1400);
    }

    #[test]
    fn total_is_conserved() {
        let (a, b) = update(1337, 1111, Outcome::BWins);
        assert_eq!(a + b, 1337 + 1111);
    }
}
