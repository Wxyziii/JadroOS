use tauri::{WebviewUrl, WebviewWindowBuilder};

fn main() {
    tauri::Builder::default()
        .setup(|app| {
            let start = "http://127.0.0.1:8765/bench".parse().unwrap();
            WebviewWindowBuilder::new(app, "bench", WebviewUrl::External(start))
                .title("JadroOS WebKit spike")
                .inner_size(850.0, 580.0)
                .decorations(true)
                .on_navigation(|url| {
                    url.scheme() == "http"
                        && url.host_str() == Some("127.0.0.1")
                        && url.port() == Some(8765)
                })
                .build()?;
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("launch research fixture");
}
