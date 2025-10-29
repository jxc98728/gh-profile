#!/bin/sh
#
# Install CUDA software ala:
# https://docs.nvidia.com/grace-ubuntu-install-guide.pdf
# Appendix A.

# currently running kernel
kcurrent=$(uname -r)

# kernel + pkg that indicates there is no need to run this script
targetkernel=6.5.0-1015-nvidia-64k
targetpkg=cuda-toolkit-12.8

# kernel + pkg that indicates we are running the necessary 6.5 HWE kernel
basekernel=6.5.0-1015-nvidia-64k
basepkg=linux-nvidia-64k-hwe-22.04

# See if our script has already run or everything is already installed
if [ $kcurrent = $targetkernel ] && dpkg -V $targetpkg >/dev/null 2>&1; then
    echo "Already running the right kernel and Cuda packages installed."
    exit 0
fi

# Otherwise the node should be running the 6.5 HWE kernel or the nvidia.ko
# module loaded below will cause great grief! (CPU lockups)
if [ ! $kcurrent = $basekernel ] || ! dpkg -V $basepkg >/dev/null 2>&1; then
    echo "Must be running $basekernel kernel with $basepkg installed!"
    exit 1
fi

if ! dpkg -V cuda-keyring >/dev/null 2>&1; then
    kring='https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2204/sbsa/cuda-keyring_1.1-1_all.deb'
    wget $kring || {
	echo "Could not download cuda-keyring: $kring!"
	exit 1
    }
    dpkg -i cuda-keyring*.deb || {
	echo "Could not install cuda-keyring!"
	exit 1
    }
fi

# XXX Before the CUDA kernel modules get built, we need to make gcc-12 the
# default compiler due to gcc-11 not recognizing "-fsanitize=shadow-call-stack"
# which the modules get built with.
# --- Check Phase ---
# 1. Check for gcc version 12
gcc_check=""
if [ -e /usr/bin/gcc ]; then
    gcc_check=$(/usr/bin/gcc -v 2>&1 | grep '^gcc version 12')
fi

# 2. Check for g++ version 12
gpp_check=""
if [ -e /usr/bin/g++ ]; then
    gpp_check=$(/usr/bin/g++ -v 2>&1 | grep '^gcc version 12')
fi

# --- Installation Phase ---

# 3. Prepare a list of packages that need installation
packages_to_install=""
if [ -z "$gcc_check" ]; then
    packages_to_install="gcc-12"
fi
if [ -z "$gpp_check" ]; then
    packages_to_install="$packages_to_install g++-12"
fi

# 4. If the list is not empty (i.e., installation is required)
if [ ! -z "$packages_to_install" ]; then
    
    echo "Installing or updating the following packages: $packages_to_install"
    
    # 5. Run update once
    apt-get update
    
    # 6. Install all necessary packages at once
    apt-get install -y $packages_to_install || {
        echo "ERROR: Could not install required packages: $packages_to_install"
        exit 1
    }
    
    # 7. Configure alternatives for installed packages
    if [ -z "$gcc_check" ]; then
        update-alternatives --install /usr/bin/gcc gcc /usr/bin/gcc-12 12
    fi
    if [ -z "$gpp_check" ]; then
        update-alternatives --install /usr/bin/g++ g++ /usr/bin/g++-12 12
    fi
    
    echo "gcc-12 and g++-12 have been successfully configured as default."
else
    echo "GCC and G++ are already configured to version 12."
fi

if ! dpkg -V cuda-toolkit-12-8 >/dev/null 2>&1; then
    apt-get update
    apt-get install -y cuda-toolkit-12-8 || {
	echo "Could not install cuda-toolkit!"
	exit 1
    }
    apt-get install -y nvidia-kernel-open-570 cuda-drivers-570 || {
	echo "Could not install nvidia kernel or Cuda drivers!"
	exit 1
    }

    #
    # Need to reboot after this is done
    #
    sync
    reboot now
fi

exit 0
