import spaces
import gradio as gr
import main

@spaces.GPU
def ping():
    return "OK"

with gr.Blocks() as demo:
    gr.Markdown("## Sarf AI API\nBackend ishlayapti.")

if __name__ == "__main__":
    app, _, _ = demo.launch(
        server_name="0.0.0.0",
        server_port=7860,
        ssr_mode=False,
        prevent_thread_lock=True,
    )
    for route in main.app.routes:
        if getattr(route, "path", None) != "/":
            app.routes.append(route)
    demo.block_thread()
