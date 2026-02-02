import { Composition, registerRoot } from "remotion";
import { ZaplrDemo } from "./ZaplrDemo";

const RemotionRoot = () => {
  return (
    <Composition
      id="ZaplrDemo"
      component={ZaplrDemo}
      durationInFrames={300}
      fps={30}
      width={1920}
      height={1080}
    />
  );
};

registerRoot(RemotionRoot);
