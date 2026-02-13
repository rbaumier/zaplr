use crate::common::rust_log;

#[derive(Debug, Clone)]
pub struct Element {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
    pub title: String,
    pub label: String,
}

#[derive(Debug)]
pub struct State {
    elements: Vec<Element>,
    selected_index: usize,
    shortcut_start_index: usize,
    is_showing: bool,
}

impl State {
    pub fn new() -> Self {
        Self {
            elements: Vec::new(),
            selected_index: 0,
            shortcut_start_index: 0,
            is_showing: false,
        }
    }

    pub fn elements(&self) -> &[Element] {
        &self.elements
    }

    pub fn selected_index(&self) -> usize {
        self.selected_index
    }

    pub fn shortcut_start_index(&self) -> usize {
        self.shortcut_start_index
    }

    pub fn is_showing(&self) -> bool {
        self.is_showing
    }
}

#[derive(Debug)]
pub enum Action {
    Show {
        elements: Vec<Element>,
        selected_index: usize,
        shortcut_start_index: usize,
    },
    SelectIndex(usize),
    Hide,
}

#[derive(Debug, Clone, PartialEq)]
pub enum StateDiff {
    FullRender,
    UpdateSelection { old_index: usize, new_index: usize },
    Hide,
}

impl State {
    pub fn dispatch(&mut self, action: Action) -> StateDiff {
        match action {
            Action::Show { elements, selected_index, shortcut_start_index } => {
                self.selected_index = if elements.is_empty() {
                    0
                } else {
                    selected_index.min(elements.len() - 1)
                };
                self.elements = elements;
                self.shortcut_start_index = shortcut_start_index;
                self.is_showing = true;
                StateDiff::FullRender
            }

            Action::SelectIndex(new_index) => {
                rust_log(&format!("🦀 SelectIndex: is_showing={}, new_index={}, elements.len()={}",
                    self.is_showing, new_index, self.elements.len()));

                // If not showing, no-op (return UpdateSelection with same indices)
                if !self.is_showing {
                    rust_log("   → Not showing, returning no-op UpdateSelection");
                    return StateDiff::UpdateSelection {
                        old_index: self.selected_index,
                        new_index: self.selected_index
                    };
                }

                // Clamp new_index to valid range (defensive programming)
                let new_index = if self.elements.is_empty() {
                    0
                } else {
                    new_index.min(self.elements.len() - 1)
                };

                let old_index = self.selected_index;
                if old_index == new_index {
                    rust_log("   → Same index, returning no-op UpdateSelection");
                    return StateDiff::UpdateSelection { old_index, new_index }; // No-op
                }

                rust_log(&format!("   → Returning UpdateSelection: {} -> {}", old_index, new_index));
                self.selected_index = new_index;
                StateDiff::UpdateSelection { old_index, new_index }
            }

            Action::Hide => {
                self.is_showing = false;
                self.elements.clear();
                self.selected_index = 0;
                StateDiff::Hide
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_show_action_returns_full_render() {
        let mut state = State::new();

        let elements = vec![
            Element {
                x: 0.0, y: 0.0, width: 100.0, height: 50.0,
                title: "Find".to_string(),
                label: "Find ⌘1".to_string(),
            },
            Element {
                x: 0.0, y: 50.0, width: 100.0, height: 50.0,
                title: "Filter".to_string(),
                label: "Filter ⌘2".to_string(),
            },
        ];

        let diff = state.dispatch(Action::Show {
            elements: elements.clone(),
            selected_index: 0,
            shortcut_start_index: 0,
        });

        assert_eq!(diff, StateDiff::FullRender);
        assert_eq!(state.elements().len(), 2);
        assert_eq!(state.selected_index(), 0);
        assert_eq!(state.shortcut_start_index(), 0);
        assert!(state.is_showing());
    }

    #[test]
    fn test_select_index_returns_update_selection() {
        let mut state = State::new();

        // Setup: Show with 3 elements
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A ⌘1".to_string() },
            Element { x: 0.0, y: 50.0, width: 100.0, height: 50.0, title: "B".to_string(), label: "B ⌘2".to_string() },
            Element { x: 0.0, y: 100.0, width: 100.0, height: 50.0, title: "C".to_string(), label: "C ⌘3".to_string() },
        ];

        state.dispatch(Action::Show {
            elements,
            selected_index: 0,
            shortcut_start_index: 0,
        });

        // Test: SelectIndex(2)
        let diff = state.dispatch(Action::SelectIndex(2));

        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 2 });
        assert_eq!(state.selected_index(), 2);
    }

    #[test]
    fn test_select_same_index_is_noop() {
        let mut state = State::new();

        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
        ];

        state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });

        let diff = state.dispatch(Action::SelectIndex(0));

        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 0 });
        assert_eq!(state.selected_index(), 0);
    }

    #[test]
    fn test_hide_clears_state() {
        let mut state = State::new();

        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
        ];

        state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });
        assert!(state.is_showing());

        let diff = state.dispatch(Action::Hide);

        assert_eq!(diff, StateDiff::Hide);
        assert!(!state.is_showing());
        assert_eq!(state.elements().len(), 0);
        assert_eq!(state.selected_index(), 0);
    }

    #[test]
    fn test_show_with_empty_elements() {
        let mut state = State::new();
        let diff = state.dispatch(Action::Show {
            elements: vec![],
            selected_index: 0,
            shortcut_start_index: 0,
        });

        assert_eq!(diff, StateDiff::FullRender);
        assert!(state.is_showing());
        assert_eq!(state.elements().len(), 0);
    }

    #[test]
    fn test_show_with_selected_beyond_len() {
        let mut state = State::new();
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
        ];

        let diff = state.dispatch(Action::Show {
            elements,
            selected_index: 5,
            shortcut_start_index: 0,
        });

        assert_eq!(diff, StateDiff::FullRender);
        assert_eq!(state.selected_index(), 0); // Clamped to len-1 = 0
        assert!(state.is_showing());
    }

    #[test]
    fn test_show_with_shortcut_beyond_len() {
        let mut state = State::new();
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
        ];

        let diff = state.dispatch(Action::Show {
            elements,
            selected_index: 0,
            shortcut_start_index: 10,
        });

        assert_eq!(diff, StateDiff::FullRender);
        assert_eq!(state.shortcut_start_index(), 10);
        assert!(state.is_showing());
    }

    #[test]
    fn test_multiple_consecutive_shows() {
        let mut state = State::new();

        let elements_a = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
        ];
        state.dispatch(Action::Show { elements: elements_a, selected_index: 0, shortcut_start_index: 0 });
        assert_eq!(state.elements().len(), 1);
        assert_eq!(state.elements()[0].title, "A");

        let elements_b = vec![
            Element { x: 1.0, y: 1.0, width: 200.0, height: 100.0, title: "B".to_string(), label: "B".to_string() },
            Element { x: 2.0, y: 2.0, width: 200.0, height: 100.0, title: "C".to_string(), label: "C".to_string() },
        ];
        let diff = state.dispatch(Action::Show { elements: elements_b, selected_index: 1, shortcut_start_index: 0 });

        assert_eq!(diff, StateDiff::FullRender);
        assert_eq!(state.elements().len(), 2);
        assert_eq!(state.elements()[0].title, "B");
        assert_eq!(state.selected_index(), 1);
        assert!(state.is_showing());
    }

    #[test]
    fn test_multiple_consecutive_hides() {
        let mut state = State::new();
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
        ];
        state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });

        let diff1 = state.dispatch(Action::Hide);
        assert_eq!(diff1, StateDiff::Hide);
        assert!(!state.is_showing());

        let diff2 = state.dispatch(Action::Hide);
        assert_eq!(diff2, StateDiff::Hide);
        assert!(!state.is_showing());
        assert_eq!(state.elements().len(), 0);
    }

    #[test]
    fn test_select_index_when_not_showing() {
        let mut state = State::new();

        let diff = state.dispatch(Action::SelectIndex(2));

        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 0 });
        assert_eq!(state.selected_index(), 0);
        assert!(!state.is_showing());
    }

    #[test]
    fn test_select_index_at_boundary() {
        let mut state = State::new();
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
            Element { x: 0.0, y: 50.0, width: 100.0, height: 50.0, title: "B".to_string(), label: "B".to_string() },
            Element { x: 0.0, y: 100.0, width: 100.0, height: 50.0, title: "C".to_string(), label: "C".to_string() },
        ];
        state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });

        let diff = state.dispatch(Action::SelectIndex(2));

        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 2 });
        assert_eq!(state.selected_index(), 2);
    }

    #[test]
    fn test_select_index_beyond_boundary() {
        let mut state = State::new();
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
            Element { x: 0.0, y: 50.0, width: 100.0, height: 50.0, title: "B".to_string(), label: "B".to_string() },
        ];
        state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });

        // index 5 should be clamped to 1 (len - 1)
        let diff = state.dispatch(Action::SelectIndex(5));

        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 1 });
        assert_eq!(state.selected_index(), 1);
    }

    #[test]
    fn test_full_lifecycle() {
        let mut state = State::new();

        // Show
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
            Element { x: 0.0, y: 50.0, width: 100.0, height: 50.0, title: "B".to_string(), label: "B".to_string() },
            Element { x: 0.0, y: 100.0, width: 100.0, height: 50.0, title: "C".to_string(), label: "C".to_string() },
        ];
        let diff = state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });
        assert_eq!(diff, StateDiff::FullRender);
        assert!(state.is_showing());

        // SelectIndex 1
        let diff = state.dispatch(Action::SelectIndex(1));
        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 1 });

        // SelectIndex 2
        let diff = state.dispatch(Action::SelectIndex(2));
        assert_eq!(diff, StateDiff::UpdateSelection { old_index: 1, new_index: 2 });

        // Hide
        let diff = state.dispatch(Action::Hide);
        assert_eq!(diff, StateDiff::Hide);
        assert!(!state.is_showing());
        assert_eq!(state.elements().len(), 0);

        // Show again
        let elements = vec![
            Element { x: 0.0, y: 0.0, width: 50.0, height: 25.0, title: "X".to_string(), label: "X".to_string() },
        ];
        let diff = state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });
        assert_eq!(diff, StateDiff::FullRender);
        assert!(state.is_showing());
        assert_eq!(state.elements().len(), 1);
        assert_eq!(state.elements()[0].title, "X");
        assert_eq!(state.selected_index(), 0);
    }

    #[test]
    fn test_elements_accessor() {
        let mut state = State::new();
        let elements = vec![
            Element { x: 10.0, y: 20.0, width: 300.0, height: 400.0, title: "Find".to_string(), label: "Find ⌘F".to_string() },
            Element { x: 50.0, y: 60.0, width: 150.0, height: 200.0, title: "Replace".to_string(), label: "Replace ⌘R".to_string() },
        ];
        state.dispatch(Action::Show { elements, selected_index: 1, shortcut_start_index: 0 });

        let elems = state.elements();
        assert_eq!(elems.len(), 2);
        assert_eq!(elems[0].title, "Find");
        assert_eq!(elems[0].label, "Find ⌘F");
        assert_eq!(elems[0].x, 10.0);
        assert_eq!(elems[0].y, 20.0);
        assert_eq!(elems[0].width, 300.0);
        assert_eq!(elems[0].height, 400.0);
        assert_eq!(elems[1].title, "Replace");
        assert_eq!(elems[1].label, "Replace ⌘R");
    }
}
