pub fn value() -> u8 {
    42
}

#[test]
fn returns_the_value() {
    assert_eq!(value(), 42);
}
